import {createHash} from 'node:crypto';
import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor, customer, ApiError, type Verify} from './auth.js';
import {tx} from './db.js';

const security = [{bearerAuth: []}];
const params = {type: 'object', additionalProperties: false, required: ['id'], properties: {
  id: {type: 'string', pattern: '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'},
}};

const pagination = {type:'object',additionalProperties:false,properties:{limit:{type:'string',pattern:'^(?:[1-9]|[1-9][0-9]|100)

// Every holdings query binds the authenticated party, never a request party id.
const holdings = `SELECT l.id,l.status,v.name,v.id AS listing_version_id,
  coalesce(pr.derived_stage,0)::int AS stage,
  sum(c.amount_cents)::text AS contributed_cents,
  coalesce(sum(r.amount_cents),0)::text AS refunded_cents,
  count(*)::int AS contribution_count,max(c.created_at) AS last_contribution_at
  FROM contributions c JOIN listings l ON l.id=c.listing_id
  JOIN listing_versions v ON v.id=c.listing_version_id
  LEFT JOIN LATERAL (SELECT sum(amount_cents) AS amount_cents FROM contribution_refunds WHERE contribution_id=c.id) r ON true
  LEFT JOIN listing_progress pr ON pr.listing_version_id=v.id
  WHERE c.party_id=$1 AND c.source='investor'`;
const group = ' GROUP BY l.id,l.status,v.id,v.name,pr.derived_stage';

export function registerInvestorRead(app: FastifyInstance, pool: Pool, verify: Verify) {
  app.get<{Params: {id: string}}>('/api/v1/listings/:id', {schema: {security, params}}, async (req, reply) => {
    const party = customer(await actor(req, pool, verify));
    reply.header('Cache-Control', 'no-store');
    // A current eligible investor may inspect a live listing; an existing
    // contributor may still inspect their approved terms after funding closes.
    // No counterpart identity, uploaded evidence or other investor is exposed.
    const result = await pool.query(`SELECT l.id,l.status,l.listing_number,
      v.id AS approved_version_id,v.name,v.category_id,v.origin_country_id,v.destination_country_id,
      o.name AS origin_name,d.name AS destination_name,v.funding_target_cents::text,
      v.expected_sale_cents::text,v.minimum_investment_cents::text,
      v.manager_capital_pct::text,v.investor_profit_pct::text,v.cycle_days,
      coalesce(pr.derived_stage,0)::int AS stage,
      (s.raised_cents-s.refunded_cents)::text AS raised_cents,
      greatest(v.funding_target_cents-s.raised_cents+s.refunded_cents,0)::text AS remaining_cents,
      fr.code AS financial_rule_code,fr.revision AS financial_rule_revision,
      coalesce(sd.shareholder_listing,false) AS shareholder_listing,coalesce(sd.deposit_waived,false) AS deposit_waived,
      sd.stand_in_cents,sd.stand_in_bps,sd.shareholder_share_bps,sd.reserve_share_bps
      FROM listings l JOIN listing_versions v ON v.id=l.approved_version_id
      JOIN countries o ON o.id=v.origin_country_id JOIN countries d ON d.id=v.destination_country_id
      JOIN financial_rule_versions fr ON fr.id=v.financial_rule_version_id
      JOIN listing_capital_summary s ON s.listing_id=l.id
      LEFT JOIN listing_progress pr ON pr.listing_version_id=v.id
      LEFT JOIN public.approved_shareholder_disclosure sd ON sd.listing_version_id=v.id
      WHERE l.id=$1 AND (
        EXISTS(SELECT 1 FROM contributions c WHERE c.listing_id=l.id AND c.party_id=$2 AND c.source='investor')
        OR (l.status='live' AND EXISTS(SELECT 1 FROM parties p JOIN party_roles r ON r.party_id=p.id
          AND r.role_code='investor' AND r.status='active' WHERE p.id=$2 AND p.status='active' AND p.kyc_status='approved'
          AND NOT EXISTS(SELECT 1 FROM party_restrictions x WHERE x.party_id=p.id
            AND x.restriction_type IN ('investment_block','account_suspension')
            AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL))))`, [req.params.id, party]);
    if (!result.rowCount) throw new ApiError(404, 'not_found');
    return result.rows[0];
  });

  app.get<{Querystring:Page}>('/api/v1/me/portfolio', {schema: {security,querystring:pagination}}, async (req, reply) => {
    const party = customer(await actor(req, pool, verify));
    reply.header('Cache-Control', 'no-store');
    // Summary, page and change fingerprint come from a single statement snapshot.
    const limit=Number(req.query.limit??100),offset=Number(req.query.offset??0);
    const result=await pool.query(`WITH own AS MATERIALIZED (${holdings+group}),
      page AS (SELECT h.id,h.status,h.name,h.listing_version_id,h.stage,h.contributed_cents,h.refunded_cents,h.contribution_count,h.last_contribution_at
        FROM own h ORDER BY h.last_contribution_at DESC,h.id DESC,h.listing_version_id DESC OFFSET $2 LIMIT $3)
      SELECT coalesce((SELECT jsonb_agg(to_jsonb(p) ORDER BY p.last_contribution_at DESC,p.id DESC,p.listing_version_id DESC) FROM page p),'[]'::jsonb) items,
        (SELECT jsonb_build_object('contributedCents',coalesce(sum(h.contributed_cents::numeric),0)::text,'refundedCents',coalesce(sum(h.refunded_cents::numeric),0)::text,'holdingCount',count(*)::text) FROM own h) summary,
        (SELECT ${digest('h','h.last_contribution_at DESC,h.id DESC,h.listing_version_id DESC')} FROM own h) snapshot`,[party,offset,limit+1]);
    const row=result.rows[0];
    verifySnapshot(req.query.snapshot,row.snapshot);
    return {items:row.items.slice(0,limit),hasMore:row.items.length>limit,summary:row.summary,snapshot:row.snapshot};
  });

  app.get<{Params:{id:string};Querystring:HoldingPage}>('/api/v1/me/portfolio/:id',{schema:{security,params,querystring:holdingPagination}},async(req,reply)=>{
    const party=customer(await actor(req,pool,verify));
    reply.header('Cache-Control','no-store');
    const version=req.query.versionId;
    // Both queries use the same read-only repeatable snapshot; no journal lookup
    // occurs until an actor-owned, unambiguous holding has been established.
    return tx(pool,async c=>{
      const result=await c.query(holdings+' AND l.id=$2'+(version===undefined?'':' AND v.id=$3')+group,
        version===undefined?[party,req.params.id]:[party,req.params.id,version]);
      if(!result.rowCount)throw new ApiError(404,'not_found');
      if(result.rowCount!==1)throw new ApiError(409,'portfolio_version_conflict');
      const holding=result.rows[0];
      const limit=Number(req.query.limit??100),offset=Number(req.query.offset??0);
      const records=await c.query(`WITH own AS MATERIALIZED (
        SELECT c.id,c.amount_cents::text,c.created_at,c.ledger_transaction_id,coalesce(r.amount_cents,0)::text AS refunded_cents
        FROM contributions c LEFT JOIN LATERAL (SELECT sum(amount_cents) AS amount_cents FROM contribution_refunds WHERE contribution_id=c.id) r ON true
        WHERE c.party_id=$1 AND c.listing_id=$2 AND c.source='investor' AND c.listing_version_id=$5),
        page AS (SELECT o.id,o.amount_cents,o.created_at,o.ledger_transaction_id,o.refunded_cents FROM own o ORDER BY o.created_at DESC,o.id DESC OFFSET $3 LIMIT $4)
        SELECT coalesce((SELECT jsonb_agg(to_jsonb(p) ORDER BY p.created_at DESC,p.id DESC) FROM page p),'[]'::jsonb) items,
          (SELECT ${digest('o','o.created_at DESC,o.id DESC')} FROM own o) snapshot`,
        [party,req.params.id,offset,limit+1,holding.listing_version_id]);
      const row=records.rows[0];
      const snapshot=createHash('sha256').update(JSON.stringify(holding)).update(':').update(row.snapshot).digest('hex');
      verifySnapshot(req.query.snapshot,snapshot);
      return {...holding,contributions:row.items.slice(0,limit),hasMore:row.items.length>limit,snapshot};
    },{readOnlySnapshot:true});
  });
  app.get<{Params:{id:string};Querystring:{versionId?:string}}>('/api/v1/listings/:id/progress',{schema:{security,params,querystring:progressQuery}},async(req,reply)=>{
    const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
    const version=req.query.versionId;
    try{return (version===undefined?await pool.query('SELECT public.investor_listing_progress($1,$2) result',[a.id,req.params.id]):await pool.query('SELECT public.investor_holding_progress($1,$2,$3) result',[a.id,req.params.id,version])).rows[0].result}catch(e){const code=(e as {code?:string}).code;if(code==='P0002')throw new ApiError(404,'not_found');if(code==='42501')throw new ApiError(403,'forbidden');throw e}
  });
  app.get<{Querystring:Page}>('/api/v1/me/returns',{schema:{security,querystring:pagination}},async(req,reply)=>{
    const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
    try{
      const result=(await pool.query('SELECT public.investor_posted_returns_page($1,$2,$3) result',[a.id,Number(req.query.offset??0),Number(req.query.limit??100)])).rows[0].result;
      verifySnapshot(req.query.snapshot,result.snapshot);
      return result;
    }catch(e){const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'forbidden');if(code==='22023')throw new ApiError(400,'invalid_request');throw e}
  });
}
},offset:{type:'string',pattern:'^(?:0|[1-9][0-9]{0,4}|100000)

// Every holdings query binds the authenticated party, never a request party id.
const holdings = `SELECT l.id,l.status,v.name,v.id AS listing_version_id,
  coalesce(pr.derived_stage,0)::int AS stage,
  sum(c.amount_cents)::text AS contributed_cents,
  coalesce(sum(r.amount_cents),0)::text AS refunded_cents,
  count(*)::int AS contribution_count,max(c.created_at) AS last_contribution_at
  FROM contributions c JOIN listings l ON l.id=c.listing_id
  JOIN listing_versions v ON v.id=c.listing_version_id
  LEFT JOIN LATERAL (SELECT sum(amount_cents) AS amount_cents FROM contribution_refunds WHERE contribution_id=c.id) r ON true
  LEFT JOIN listing_progress pr ON pr.listing_version_id=v.id
  WHERE c.party_id=$1 AND c.source='investor'`;
const group = ' GROUP BY l.id,l.status,v.id,v.name,pr.derived_stage';

export function registerInvestorRead(app: FastifyInstance, pool: Pool, verify: Verify) {
  app.get<{Params: {id: string}}>('/api/v1/listings/:id', {schema: {security, params}}, async (req, reply) => {
    const party = customer(await actor(req, pool, verify));
    reply.header('Cache-Control', 'no-store');
    // A current eligible investor may inspect a live listing; an existing
    // contributor may still inspect their approved terms after funding closes.
    // No counterpart identity, uploaded evidence or other investor is exposed.
    const result = await pool.query(`SELECT l.id,l.status,l.listing_number,
      v.id AS approved_version_id,v.name,v.category_id,v.origin_country_id,v.destination_country_id,
      o.name AS origin_name,d.name AS destination_name,v.funding_target_cents::text,
      v.expected_sale_cents::text,v.minimum_investment_cents::text,
      v.manager_capital_pct::text,v.investor_profit_pct::text,v.cycle_days,
      coalesce(pr.derived_stage,0)::int AS stage,
      (s.raised_cents-s.refunded_cents)::text AS raised_cents,
      greatest(v.funding_target_cents-s.raised_cents+s.refunded_cents,0)::text AS remaining_cents,
      fr.code AS financial_rule_code,fr.revision AS financial_rule_revision,
      coalesce(sd.shareholder_listing,false) AS shareholder_listing,coalesce(sd.deposit_waived,false) AS deposit_waived,
      sd.stand_in_cents,sd.stand_in_bps,sd.shareholder_share_bps,sd.reserve_share_bps
      FROM listings l JOIN listing_versions v ON v.id=l.approved_version_id
      JOIN countries o ON o.id=v.origin_country_id JOIN countries d ON d.id=v.destination_country_id
      JOIN financial_rule_versions fr ON fr.id=v.financial_rule_version_id
      JOIN listing_capital_summary s ON s.listing_id=l.id
      LEFT JOIN listing_progress pr ON pr.listing_version_id=v.id
      LEFT JOIN public.approved_shareholder_disclosure sd ON sd.listing_version_id=v.id
      WHERE l.id=$1 AND (
        EXISTS(SELECT 1 FROM contributions c WHERE c.listing_id=l.id AND c.party_id=$2 AND c.source='investor')
        OR (l.status='live' AND EXISTS(SELECT 1 FROM parties p JOIN party_roles r ON r.party_id=p.id
          AND r.role_code='investor' AND r.status='active' WHERE p.id=$2 AND p.status='active' AND p.kyc_status='approved'
          AND NOT EXISTS(SELECT 1 FROM party_restrictions x WHERE x.party_id=p.id
            AND x.restriction_type IN ('investment_block','account_suspension')
            AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL))))`, [req.params.id, party]);
    if (!result.rowCount) throw new ApiError(404, 'not_found');
    return result.rows[0];
  });

  app.get<{Querystring:Page}>('/api/v1/me/portfolio', {schema: {security,querystring:pagination}}, async (req, reply) => {
    const party = customer(await actor(req, pool, verify));
    reply.header('Cache-Control', 'no-store');
    // Explicit cap is surfaced, not silently presented as a full account total.
    const limit=Number(req.query.limit??100),offset=Number(req.query.offset??0);
    const result = await pool.query(holdings + group + ' ORDER BY max(c.created_at) DESC,l.id DESC,v.id DESC OFFSET $2 LIMIT $3', [party,offset,limit+1]);
    return {items: result.rows.slice(0, limit), hasMore: result.rows.length > limit};
  });

  app.get<{Params: {id: string};Querystring:Page}>('/api/v1/me/portfolio/:id', {schema: {security, params,querystring:pagination}}, async (req, reply) => {
    const party = customer(await actor(req, pool, verify));
    reply.header('Cache-Control', 'no-store');
    const result = await pool.query(holdings + ' AND l.id=$2' + group, [party, req.params.id]);
    if (!result.rowCount) throw new ApiError(404, 'not_found');
    // Funding pins the approved version. Fail closed rather than presenting
    // one revision's totals with another's historical contribution records.
    if (result.rowCount !== 1) throw new ApiError(409, 'portfolio_version_conflict');
    // Only the owner's journal references, never the listing's full ledger.
    const limit=Number(req.query.limit??100),offset=Number(req.query.offset??0);
    const contributions = await pool.query(`SELECT c.id,c.amount_cents::text,c.created_at,
      c.ledger_transaction_id,coalesce(r.amount_cents,0)::text AS refunded_cents
      FROM contributions c LEFT JOIN LATERAL (SELECT sum(amount_cents) AS amount_cents FROM contribution_refunds WHERE contribution_id=c.id) r ON true
      WHERE c.party_id=$1 AND c.listing_id=$2 AND c.source='investor' AND c.listing_version_id=$5
      ORDER BY c.created_at DESC,c.id DESC OFFSET $3 LIMIT $4`, [party, req.params.id,offset,limit+1,result.rows[0].listing_version_id]);
    return {...result.rows[0], contributions: contributions.rows.slice(0, limit), hasMore: contributions.rows.length > limit};
  });
  app.get<{Params:{id:string}}>('/api/v1/listings/:id/progress',{schema:{security,params}},async(req,reply)=>{
    const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
    try{return (await pool.query('SELECT public.investor_listing_progress($1,$2) result',[a.id,req.params.id])).rows[0].result}catch(e){const code=(e as {code?:string}).code;if(code==='P0002')throw new ApiError(404,'not_found');if(code==='42501')throw new ApiError(403,'forbidden');throw e}
  });
  app.get<{Querystring:Page}>('/api/v1/me/returns',{schema:{security,querystring:pagination}},async(req,reply)=>{
    const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
    try{return (await pool.query('SELECT public.investor_posted_returns($1,$2,$3) result',[a.id,Number(req.query.offset??0),Number(req.query.limit??100)])).rows[0].result}catch(e){const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'forbidden');if(code==='22023')throw new ApiError(400,'invalid_request');throw e}
  });
}
},snapshot:{type:'string',pattern:'^[0-9a-f]{64}

// Every holdings query binds the authenticated party, never a request party id.
const holdings = `SELECT l.id,l.status,v.name,v.id AS listing_version_id,
  coalesce(pr.derived_stage,0)::int AS stage,
  sum(c.amount_cents)::text AS contributed_cents,
  coalesce(sum(r.amount_cents),0)::text AS refunded_cents,
  count(*)::int AS contribution_count,max(c.created_at) AS last_contribution_at
  FROM contributions c JOIN listings l ON l.id=c.listing_id
  JOIN listing_versions v ON v.id=c.listing_version_id
  LEFT JOIN LATERAL (SELECT sum(amount_cents) AS amount_cents FROM contribution_refunds WHERE contribution_id=c.id) r ON true
  LEFT JOIN listing_progress pr ON pr.listing_version_id=v.id
  WHERE c.party_id=$1 AND c.source='investor'`;
const group = ' GROUP BY l.id,l.status,v.id,v.name,pr.derived_stage';

export function registerInvestorRead(app: FastifyInstance, pool: Pool, verify: Verify) {
  app.get<{Params: {id: string}}>('/api/v1/listings/:id', {schema: {security, params}}, async (req, reply) => {
    const party = customer(await actor(req, pool, verify));
    reply.header('Cache-Control', 'no-store');
    // A current eligible investor may inspect a live listing; an existing
    // contributor may still inspect their approved terms after funding closes.
    // No counterpart identity, uploaded evidence or other investor is exposed.
    const result = await pool.query(`SELECT l.id,l.status,l.listing_number,
      v.id AS approved_version_id,v.name,v.category_id,v.origin_country_id,v.destination_country_id,
      o.name AS origin_name,d.name AS destination_name,v.funding_target_cents::text,
      v.expected_sale_cents::text,v.minimum_investment_cents::text,
      v.manager_capital_pct::text,v.investor_profit_pct::text,v.cycle_days,
      coalesce(pr.derived_stage,0)::int AS stage,
      (s.raised_cents-s.refunded_cents)::text AS raised_cents,
      greatest(v.funding_target_cents-s.raised_cents+s.refunded_cents,0)::text AS remaining_cents,
      fr.code AS financial_rule_code,fr.revision AS financial_rule_revision,
      coalesce(sd.shareholder_listing,false) AS shareholder_listing,coalesce(sd.deposit_waived,false) AS deposit_waived,
      sd.stand_in_cents,sd.stand_in_bps,sd.shareholder_share_bps,sd.reserve_share_bps
      FROM listings l JOIN listing_versions v ON v.id=l.approved_version_id
      JOIN countries o ON o.id=v.origin_country_id JOIN countries d ON d.id=v.destination_country_id
      JOIN financial_rule_versions fr ON fr.id=v.financial_rule_version_id
      JOIN listing_capital_summary s ON s.listing_id=l.id
      LEFT JOIN listing_progress pr ON pr.listing_version_id=v.id
      LEFT JOIN public.approved_shareholder_disclosure sd ON sd.listing_version_id=v.id
      WHERE l.id=$1 AND (
        EXISTS(SELECT 1 FROM contributions c WHERE c.listing_id=l.id AND c.party_id=$2 AND c.source='investor')
        OR (l.status='live' AND EXISTS(SELECT 1 FROM parties p JOIN party_roles r ON r.party_id=p.id
          AND r.role_code='investor' AND r.status='active' WHERE p.id=$2 AND p.status='active' AND p.kyc_status='approved'
          AND NOT EXISTS(SELECT 1 FROM party_restrictions x WHERE x.party_id=p.id
            AND x.restriction_type IN ('investment_block','account_suspension')
            AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL))))`, [req.params.id, party]);
    if (!result.rowCount) throw new ApiError(404, 'not_found');
    return result.rows[0];
  });

  app.get<{Querystring:Page}>('/api/v1/me/portfolio', {schema: {security,querystring:pagination}}, async (req, reply) => {
    const party = customer(await actor(req, pool, verify));
    reply.header('Cache-Control', 'no-store');
    // Explicit cap is surfaced, not silently presented as a full account total.
    const limit=Number(req.query.limit??100),offset=Number(req.query.offset??0);
    const result = await pool.query(holdings + group + ' ORDER BY max(c.created_at) DESC,l.id DESC,v.id DESC OFFSET $2 LIMIT $3', [party,offset,limit+1]);
    return {items: result.rows.slice(0, limit), hasMore: result.rows.length > limit};
  });

  app.get<{Params: {id: string};Querystring:Page}>('/api/v1/me/portfolio/:id', {schema: {security, params,querystring:pagination}}, async (req, reply) => {
    const party = customer(await actor(req, pool, verify));
    reply.header('Cache-Control', 'no-store');
    const result = await pool.query(holdings + ' AND l.id=$2' + group, [party, req.params.id]);
    if (!result.rowCount) throw new ApiError(404, 'not_found');
    // Funding pins the approved version. Fail closed rather than presenting
    // one revision's totals with another's historical contribution records.
    if (result.rowCount !== 1) throw new ApiError(409, 'portfolio_version_conflict');
    // Only the owner's journal references, never the listing's full ledger.
    const limit=Number(req.query.limit??100),offset=Number(req.query.offset??0);
    const contributions = await pool.query(`SELECT c.id,c.amount_cents::text,c.created_at,
      c.ledger_transaction_id,coalesce(r.amount_cents,0)::text AS refunded_cents
      FROM contributions c LEFT JOIN LATERAL (SELECT sum(amount_cents) AS amount_cents FROM contribution_refunds WHERE contribution_id=c.id) r ON true
      WHERE c.party_id=$1 AND c.listing_id=$2 AND c.source='investor' AND c.listing_version_id=$5
      ORDER BY c.created_at DESC,c.id DESC OFFSET $3 LIMIT $4`, [party, req.params.id,offset,limit+1,result.rows[0].listing_version_id]);
    return {...result.rows[0], contributions: contributions.rows.slice(0, limit), hasMore: contributions.rows.length > limit};
  });
  app.get<{Params:{id:string}}>('/api/v1/listings/:id/progress',{schema:{security,params}},async(req,reply)=>{
    const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
    try{return (await pool.query('SELECT public.investor_listing_progress($1,$2) result',[a.id,req.params.id])).rows[0].result}catch(e){const code=(e as {code?:string}).code;if(code==='P0002')throw new ApiError(404,'not_found');if(code==='42501')throw new ApiError(403,'forbidden');throw e}
  });
  app.get<{Querystring:Page}>('/api/v1/me/returns',{schema:{security,querystring:pagination}},async(req,reply)=>{
    const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
    try{return (await pool.query('SELECT public.investor_posted_returns($1,$2,$3) result',[a.id,Number(req.query.offset??0),Number(req.query.limit??100)])).rows[0].result}catch(e){const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'forbidden');if(code==='22023')throw new ApiError(400,'invalid_request');throw e}
  });
}
}}};
type Page={limit?:string;offset?:string;snapshot?:string};
type HoldingPage=Page&{versionId?:string};
const holdingPagination={...pagination,properties:{...pagination.properties,versionId:params.properties.id}};
const progressQuery={type:'object',additionalProperties:false,properties:{versionId:params.properties.id}};

// Content fingerprint, not an authorization token. Deterministic hashes over the
// actual actor-scoped rows detect changes between separate HTTP page requests.
const digest=(alias:string,order:string)=>`encode(sha256(convert_to(coalesce(string_agg(encode(sha256(convert_to(to_jsonb(${alias})::text,'UTF8')),'hex'),'' ORDER BY ${order}),''),'UTF8')),'hex')`;
function verifySnapshot(expected:string|undefined,actual:string){
  if(expected!==undefined&&expected!==actual)throw new ApiError(409,'financial_snapshot_changed');
}

// Every holdings query binds the authenticated party, never a request party id.
const holdings = `SELECT l.id,l.status,v.name,v.id AS listing_version_id,
  coalesce(pr.derived_stage,0)::int AS stage,
  sum(c.amount_cents)::text AS contributed_cents,
  coalesce(sum(r.amount_cents),0)::text AS refunded_cents,
  count(*)::int AS contribution_count,max(c.created_at) AS last_contribution_at
  FROM contributions c JOIN listings l ON l.id=c.listing_id
  JOIN listing_versions v ON v.id=c.listing_version_id
  LEFT JOIN LATERAL (SELECT sum(amount_cents) AS amount_cents FROM contribution_refunds WHERE contribution_id=c.id) r ON true
  LEFT JOIN listing_progress pr ON pr.listing_version_id=v.id
  WHERE c.party_id=$1 AND c.source='investor'`;
const group = ' GROUP BY l.id,l.status,v.id,v.name,pr.derived_stage';

export function registerInvestorRead(app: FastifyInstance, pool: Pool, verify: Verify) {
  app.get<{Params: {id: string}}>('/api/v1/listings/:id', {schema: {security, params}}, async (req, reply) => {
    const party = customer(await actor(req, pool, verify));
    reply.header('Cache-Control', 'no-store');
    // A current eligible investor may inspect a live listing; an existing
    // contributor may still inspect their approved terms after funding closes.
    // No counterpart identity, uploaded evidence or other investor is exposed.
    const result = await pool.query(`SELECT l.id,l.status,l.listing_number,
      v.id AS approved_version_id,v.name,v.category_id,v.origin_country_id,v.destination_country_id,
      o.name AS origin_name,d.name AS destination_name,v.funding_target_cents::text,
      v.expected_sale_cents::text,v.minimum_investment_cents::text,
      v.manager_capital_pct::text,v.investor_profit_pct::text,v.cycle_days,
      coalesce(pr.derived_stage,0)::int AS stage,
      (s.raised_cents-s.refunded_cents)::text AS raised_cents,
      greatest(v.funding_target_cents-s.raised_cents+s.refunded_cents,0)::text AS remaining_cents,
      fr.code AS financial_rule_code,fr.revision AS financial_rule_revision,
      coalesce(sd.shareholder_listing,false) AS shareholder_listing,coalesce(sd.deposit_waived,false) AS deposit_waived,
      sd.stand_in_cents,sd.stand_in_bps,sd.shareholder_share_bps,sd.reserve_share_bps
      FROM listings l JOIN listing_versions v ON v.id=l.approved_version_id
      JOIN countries o ON o.id=v.origin_country_id JOIN countries d ON d.id=v.destination_country_id
      JOIN financial_rule_versions fr ON fr.id=v.financial_rule_version_id
      JOIN listing_capital_summary s ON s.listing_id=l.id
      LEFT JOIN listing_progress pr ON pr.listing_version_id=v.id
      LEFT JOIN public.approved_shareholder_disclosure sd ON sd.listing_version_id=v.id
      WHERE l.id=$1 AND (
        EXISTS(SELECT 1 FROM contributions c WHERE c.listing_id=l.id AND c.party_id=$2 AND c.source='investor')
        OR (l.status='live' AND EXISTS(SELECT 1 FROM parties p JOIN party_roles r ON r.party_id=p.id
          AND r.role_code='investor' AND r.status='active' WHERE p.id=$2 AND p.status='active' AND p.kyc_status='approved'
          AND NOT EXISTS(SELECT 1 FROM party_restrictions x WHERE x.party_id=p.id
            AND x.restriction_type IN ('investment_block','account_suspension')
            AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL))))`, [req.params.id, party]);
    if (!result.rowCount) throw new ApiError(404, 'not_found');
    return result.rows[0];
  });

  app.get<{Querystring:Page}>('/api/v1/me/portfolio', {schema: {security,querystring:pagination}}, async (req, reply) => {
    const party = customer(await actor(req, pool, verify));
    reply.header('Cache-Control', 'no-store');
    // Explicit cap is surfaced, not silently presented as a full account total.
    const limit=Number(req.query.limit??100),offset=Number(req.query.offset??0);
    const result = await pool.query(holdings + group + ' ORDER BY max(c.created_at) DESC,l.id DESC,v.id DESC OFFSET $2 LIMIT $3', [party,offset,limit+1]);
    return {items: result.rows.slice(0, limit), hasMore: result.rows.length > limit};
  });

  app.get<{Params: {id: string};Querystring:Page}>('/api/v1/me/portfolio/:id', {schema: {security, params,querystring:pagination}}, async (req, reply) => {
    const party = customer(await actor(req, pool, verify));
    reply.header('Cache-Control', 'no-store');
    const result = await pool.query(holdings + ' AND l.id=$2' + group, [party, req.params.id]);
    if (!result.rowCount) throw new ApiError(404, 'not_found');
    // Funding pins the approved version. Fail closed rather than presenting
    // one revision's totals with another's historical contribution records.
    if (result.rowCount !== 1) throw new ApiError(409, 'portfolio_version_conflict');
    // Only the owner's journal references, never the listing's full ledger.
    const limit=Number(req.query.limit??100),offset=Number(req.query.offset??0);
    const contributions = await pool.query(`SELECT c.id,c.amount_cents::text,c.created_at,
      c.ledger_transaction_id,coalesce(r.amount_cents,0)::text AS refunded_cents
      FROM contributions c LEFT JOIN LATERAL (SELECT sum(amount_cents) AS amount_cents FROM contribution_refunds WHERE contribution_id=c.id) r ON true
      WHERE c.party_id=$1 AND c.listing_id=$2 AND c.source='investor' AND c.listing_version_id=$5
      ORDER BY c.created_at DESC,c.id DESC OFFSET $3 LIMIT $4`, [party, req.params.id,offset,limit+1,result.rows[0].listing_version_id]);
    return {...result.rows[0], contributions: contributions.rows.slice(0, limit), hasMore: contributions.rows.length > limit};
  });
  app.get<{Params:{id:string}}>('/api/v1/listings/:id/progress',{schema:{security,params}},async(req,reply)=>{
    const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
    try{return (await pool.query('SELECT public.investor_listing_progress($1,$2) result',[a.id,req.params.id])).rows[0].result}catch(e){const code=(e as {code?:string}).code;if(code==='P0002')throw new ApiError(404,'not_found');if(code==='42501')throw new ApiError(403,'forbidden');throw e}
  });
  app.get<{Querystring:Page}>('/api/v1/me/returns',{schema:{security,querystring:pagination}},async(req,reply)=>{
    const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
    try{return (await pool.query('SELECT public.investor_posted_returns($1,$2,$3) result',[a.id,Number(req.query.offset??0),Number(req.query.limit??100)])).rows[0].result}catch(e){const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'forbidden');if(code==='22023')throw new ApiError(400,'invalid_request');throw e}
  });
}
