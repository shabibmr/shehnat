import {createHash} from 'node:crypto';
import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor, customer, ApiError, type Verify} from './auth.js';
import {tx} from './db.js';
import {invalidQuantityProjection,readInvestorShipmentQuantities,readInvestorQuantitySummaries,type QuantityPair} from './investor-shipment-quantities.js';
import {
  renderReturnsReportCsv,
  renderReturnsReportPdf,
  renderTradesReportCsv,
  renderTradesReportPdf,
  validReportDay,
  type ReturnsReportRow,
  type TradesReportRow,
} from './investor-reports-export.js';

const security = [{bearerAuth: []}];
const params = {type: 'object', additionalProperties: false, required: ['id'], properties: {
  id: {type: 'string', pattern: '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'},
}};

const pagination = {type:'object',additionalProperties:false,properties:{limit:{type:'string',pattern:'^(?:[1-9]|[1-9][0-9]|100)$'},offset:{type:'string',pattern:'^(?:0|[1-9][0-9]{0,4}|100000)$'},snapshot:{type:'string',pattern:'^[0-9a-f]{64}$'}}};
type Page={limit?:string;offset?:string;snapshot?:string};
type HoldingPage=Page&{versionId?:string};
const holdingPagination={...pagination,properties:{...pagination.properties,versionId:params.properties.id}};
const summaryQuery={type:'object',additionalProperties:false,properties:{snapshot:pagination.properties.snapshot}};
const progressQuery={type:'object',additionalProperties:false,properties:{versionId:params.properties.id}};

const text=(pattern:string)=>({type:'string',pattern});
const closed=(properties:Record<string,unknown>)=>({type:'object',additionalProperties:false,required:Object.keys(properties),properties});
const quantitiesResponse=closed({listingId:params.properties.id,listingVersionId:params.properties.id,
  currency:{type:'string',enum:['USD']},dealAmountCents:text('^[1-9][0-9]{0,9}$'),
  shipments:{type:'array',maxItems:20,items:closed({number:{type:'integer',minimum:1},
    items:{type:'array',maxItems:100,items:closed({quantity:text('^(?:0|[1-9][0-9]{0,11})(?:\\.[0-9]{1,6})?$'),unit:{type:'string',minLength:1,maxLength:40}})}})}});

const quantityItem=closed({quantity:text('^(?:0|[1-9][0-9]{0,11})(?:\\.[0-9]{1,6})?$'),unit:{type:'string',minLength:1,maxLength:40}});
const summaryRequest={type:'object',additionalProperties:false,required:['items'],properties:{items:{type:'array',minItems:1,maxItems:100,
  items:{type:'object',additionalProperties:false,required:['listingId'],properties:{listingId:params.properties.id,versionId:params.properties.id}}}}};
const summaryResponse=closed({items:{type:'array',maxItems:100,items:closed({listingId:params.properties.id,listingVersionId:params.properties.id,
  lines:{type:'array',maxItems:3,items:quantityItem},moreLines:{type:'integer',minimum:0}})}});

// Content fingerprint, not an authorization token. Deterministic hashes over
// actor-scoped rows detect changes between separate HTTP page requests.
const digest=(alias:string,order:string)=>`encode(sha256(convert_to(coalesce(string_agg(encode(sha256(convert_to(to_jsonb(${alias})::text,'UTF8')),'hex'),'' ORDER BY ${order}),''),'UTF8')),'hex')`;
function verifySnapshot(expected:string|undefined,actual:string){
  if(expected!==undefined&&expected!==actual)throw new ApiError(409,'financial_snapshot_changed');
}

const uuidPattern=new RegExp(params.properties.id.pattern);
const unsignedCents=/^(?:0|[1-9][0-9]{0,18})$/;
const signedCents=/^(?:0|-?[1-9][0-9]{0,18})$/;
const maxBigint=9223372036854775807n,minBigint=-9223372036854775808n;
function projectionRecord(value:unknown):Record<string,unknown>{
  if(!value||typeof value!=='object'||Array.isArray(value))throw Error('invalid posted returns projection');
  return value as Record<string,unknown>;
}
function projectionUuid(value:unknown):string{
  if(typeof value!=='string'||!uuidPattern.test(value))throw Error('invalid posted returns projection');
  return value;
}
function projectionCents(value:unknown,signed=false):string{
  if(typeof value!=='string'||!(signed?signedCents:unsignedCents).test(value))throw Error('invalid posted returns projection');
  const n=BigInt(value);
  if(n>maxBigint||n<minBigint)throw Error('invalid posted returns projection');
  return value;
}
// IBD-12 account totals: sums are unbounded exact decimals (no int64 limit), the
// count is a non-negative decimal string, and the arithmetic identity of each
// allocation must survive aggregation. Anything else fails closed.
const summaryCount=/^(?:0|[1-9][0-9]*)$/,summaryUnsigned=/^(?:0|[1-9][0-9]*)$/,summarySigned=/^(?:0|-?[1-9][0-9]*)$/;
export function validatePostedReturnsSummary(value:unknown){
  const row=projectionRecord(value);
  const {allocationCount,capitalCents,profitLossCents,payoutCents,snapshot}=row;
  if(typeof allocationCount!=='string'||!summaryCount.test(allocationCount)||
    typeof capitalCents!=='string'||!summaryUnsigned.test(capitalCents)||
    typeof profitLossCents!=='string'||!summarySigned.test(profitLossCents)||
    typeof payoutCents!=='string'||!summaryUnsigned.test(payoutCents)||
    typeof snapshot!=='string'||!/^[0-9a-f]{64}$/.test(snapshot))throw Error('invalid posted returns projection');
  const count=BigInt(allocationCount),capital=BigInt(capitalCents);
  if(capital+BigInt(profitLossCents)!==BigInt(payoutCents)||
    (count===0n&&(capital!==0n||profitLossCents!=='0'))||(count>0n&&capital<count))
    throw Error('invalid posted returns projection');
  return {allocationCount,capitalCents,profitLossCents,payoutCents,snapshot};
}
// Enforce the already-published v1 response contract at the HTTP boundary.
// Do not coerce money through Number, infer a missing allocation, or expose
// additional internal database fields. A broken producer response fails closed.
export function validatePostedReturnsPage(value:unknown,limit:number){
  const page=projectionRecord(value);
  if(!Number.isInteger(limit)||limit<1||limit>100||!Array.isArray(page.items)||page.items.length>limit||
    typeof page.hasMore!=='boolean'||(page.hasMore&&page.items.length!==limit)||
    typeof page.snapshot!=='string'||!/^[0-9a-f]{64}$/.test(page.snapshot))throw Error('invalid posted returns projection');
  const seen=new Set<string>();
  let previous:{micros:bigint;id:string}|undefined;
  const items=page.items.map((value:unknown)=>{
    const row=projectionRecord(value);
    const allocation_id=projectionUuid(row.allocation_id),listing_id=projectionUuid(row.listing_id),
      listing_version_id=projectionUuid(row.listing_version_id),contribution_id=projectionUuid(row.contribution_id);
    const capital_cents=projectionCents(row.capital_cents),profit_loss_cents=projectionCents(row.profit_loss_cents,true),
      payout_cents=projectionCents(row.payout_cents);
    const posted_at=row.posted_at;
    if(seen.has(allocation_id.toLowerCase())||BigInt(capital_cents)<=0n||
      BigInt(capital_cents)+BigInt(profit_loss_cents)!==BigInt(payout_cents)||
      typeof posted_at!=='string'||!/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?(?:Z|[+-]\d{2}:\d{2})$/.test(posted_at)||
      !Number.isFinite(Date.parse(posted_at)))throw Error('invalid posted returns projection');
    // Date.parse normalizes impossible calendar dates (e.g. February 30).
    const year=Number(posted_at.slice(0,4)),month=Number(posted_at.slice(5,7)),day=Number(posted_at.slice(8,10));
    const leap=year%4===0&&(year%100!==0||year%400===0);
    const days=[31,leap?29:28,31,30,31,30,31,31,30,31,30,31];
    if(year===0||month<1||month>12||day<1||day>days[month-1]||Number(posted_at.slice(11,13))>23)
      throw Error('invalid posted returns projection');
    // PostgreSQL orders timestamptz by instant, then UUID by byte order.
    // Date.parse truncates to milliseconds; retain the remaining microseconds.
    const fraction=/\.(\d+)(?:Z|[+-]\d{2}:\d{2})$/.exec(posted_at)?.[1]??'';
    if(fraction.length>6)throw Error('invalid posted returns projection');
    const micros=BigInt(Date.parse(posted_at))*1000n+BigInt(fraction.padEnd(6,'0').slice(3));
    const id=allocation_id.toLowerCase();
    if(previous&&(micros>previous.micros||(micros===previous.micros&&id>=previous.id)))
      throw Error('invalid posted returns projection');
    previous={micros,id};
    seen.add(id);
    return {allocation_id,listing_id,listing_version_id,contribution_id,capital_cents,profit_loss_cents,payout_cents,posted_at};
  });
  return {items,hasMore:page.hasMore,snapshot:page.snapshot};
}

// Account-wide totals are PostgreSQL numeric sums, not bigint-limited individual entries.
export function validatePortfolioPage(value:unknown,limit:number,offset:number){
  const invalid=()=>{throw Error('invalid portfolio projection')};
  const record=(v:unknown):Record<string,unknown>=>{
    if(!v||typeof v!=='object'||Array.isArray(v))return invalid();
    return v as Record<string,unknown>;
  };
  const amount=(v:unknown):bigint=>{
    if(typeof v!=='string'||!/^(?:0|[1-9][0-9]*)$/.test(v))return invalid();
    return BigInt(v);
  };
  const page=record(value),summary=record(page.summary),counts=record(summary.statusCounts);
  const gross=amount(summary.contributedCents),refund=amount(summary.refundedCents),total=amount(summary.holdingCount);
  const live=amount(counts.live),completed=amount(counts.completed),other=amount(counts.other);
  if(!Number.isInteger(limit)||limit<1||limit>100||!Number.isInteger(offset)||offset<0||offset>100000||
    !Array.isArray(page.items)||typeof page.snapshot!=='string'||!/^[0-9a-f]{64}$/.test(page.snapshot)||
    refund>gross||live+completed+other!==total||(total===0n&&(gross!==0n||refund!==0n)))return invalid();
  const remaining=total>BigInt(offset)?total-BigInt(offset):0n;
  const expected=remaining>BigInt(limit+1)?BigInt(limit+1):remaining;
  if(BigInt(page.items.length)!==expected)return invalid();
  const seen=new Set<string>();
  let pageGross=0n,pageRefund=0n,pageLive=0n,pageCompleted=0n,pageOther=0n;
  for(const item of page.items){
    const row=record(item);
    if(typeof row.id!=='string'||!uuidPattern.test(row.id)||typeof row.listing_version_id!=='string'||
      !uuidPattern.test(row.listing_version_id)||typeof row.status!=='string'||!row.status)return invalid();
    const key=row.id.toLowerCase()+':'+row.listing_version_id.toLowerCase();
    const g=amount(row.contributed_cents),r=amount(row.refunded_cents);
    if(seen.has(key)||g===0n||r>g)return invalid();
    seen.add(key);pageGross+=g;pageRefund+=r;
    if(row.status==='live')pageLive++;else if(row.status==='completed')pageCompleted++;else pageOther++;
  }
  if(pageGross>gross||pageRefund>refund||pageGross-pageRefund>gross-refund||
    pageLive>live||pageCompleted>completed||pageOther>other)return invalid();
  if(offset===0&&BigInt(page.items.length)===total&&(pageGross!==gross||pageRefund!==refund||
    pageLive!==live||pageCompleted!==completed||pageOther!==other))return invalid();
  return {items:page.items.slice(0,limit),hasMore:page.items.length>limit,summary:page.summary,snapshot:page.snapshot};
}

// The detail query and its contribution page share a repeatable-read snapshot.
function detailRecord(value:unknown):Record<string,unknown>{
  if(!value||typeof value!=='object'||Array.isArray(value))throw Error('invalid portfolio detail projection');
  return value as Record<string,unknown>;
}
function detailAmount(value:unknown):bigint{
  if(typeof value!=='string'||!/^(?:0|[1-9][0-9]*)$/.test(value))throw Error('invalid portfolio detail projection');
  return BigInt(value);
}
function detailUuid(value:unknown):string{
  if(typeof value!=='string'||!uuidPattern.test(value))throw Error('invalid portfolio detail projection');
  return value.toLowerCase();
}
export function validatePortfolioHolding(value:unknown,listingId:string,versionId?:string){
  const h=detailRecord(value);
  if(detailUuid(h.id)!==detailUuid(listingId)||
    (versionId!==undefined&&detailUuid(h.listing_version_id)!==detailUuid(versionId)))
    throw Error('invalid portfolio detail projection');
  detailUuid(h.listing_version_id);
  const gross=detailAmount(h.contributed_cents),refund=detailAmount(h.refunded_cents);
  if(gross===0n||refund>gross||typeof h.contribution_count!=='number'||
    !Number.isSafeInteger(h.contribution_count)||h.contribution_count<1)
    throw Error('invalid portfolio detail projection');
  return h;
}
export function validatePortfolioContributions(holding:unknown,value:unknown,limit:number,offset:number){
  const h=detailRecord(holding),page=detailRecord(value);
  const gross=detailAmount(h.contributed_cents),refund=detailAmount(h.refunded_cents),count=h.contribution_count;
  if(typeof count!=='number'||!Number.isSafeInteger(count)||count<1||
    !Number.isInteger(limit)||limit<1||limit>100||!Number.isInteger(offset)||offset<0||offset>100000||
    !Array.isArray(page.items)||page.items.length!==Math.min(limit+1,Math.max(0,count-offset))||
    typeof page.snapshot!=='string'||!/^[0-9a-f]{64}$/.test(page.snapshot))
    throw Error('invalid portfolio detail projection');
  const seen=new Set<string>();let pageGross=0n,pageRefund=0n;
  for(const item of page.items){
    const row=detailRecord(item),id=detailUuid(row.id);
    detailUuid(row.ledger_transaction_id);
    const g=detailAmount(row.amount_cents),r=detailAmount(row.refunded_cents);
    if(seen.has(id)||g===0n||r>g)throw Error('invalid portfolio detail projection');
    seen.add(id);pageGross+=g;pageRefund+=r;
  }
  if(pageGross>gross||pageRefund>refund||pageGross-pageRefund>gross-refund||
    (offset===0&&page.items.length===count&&(pageGross!==gross||pageRefund!==refund)))
    throw Error('invalid portfolio detail projection');
  return {items:page.items.slice(0,limit),hasMore:page.items.length>limit,snapshot:page.snapshot};
}

// Every holdings query binds the authenticated party, never a request party id.
const holdings = `SELECT l.id,l.status,v.name,v.id AS listing_version_id,v.funding_target_cents::text AS deal_amount_cents,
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
    const a = await actor(req, pool, verify);
    const party = customer(a);
    reply.header('Cache-Control', 'no-store');
    // A current eligible investor may inspect a live listing; an existing
    // contributor may still inspect their approved terms after funding closes.
    // No counterpart identity, uploaded evidence or other investor is exposed.
    // Reuse the effective 065 restricted read authorization (including
    // residence-country investment restrictions), not a new disclosure policy
    // or a raw country-restriction table grant. Both reads share one snapshot.
    return tx(pool,async c=>{
    try{
      const access=(await c.query('SELECT public.investor_listing_progress($1,$2) result',[a.id,req.params.id])).rows[0]?.result;
      if(!access)throw new ApiError(404,'not_found');
    }catch(e){const code=(e as {code?:string}).code;if(code==='P0002')throw new ApiError(404,'not_found');if(code==='42501')throw new ApiError(403,'forbidden');throw e}
    const result = await c.query(`SELECT l.id,l.status,l.listing_number,
      v.id AS approved_version_id,v.name,v.category_id,v.origin_country_id,v.destination_country_id,
      o.name AS origin_name,d.name AS destination_name,v.funding_target_cents::text,
      v.expected_sale_cents::text,v.minimum_investment_cents::text,
      v.manager_capital_pct::text,v.investor_profit_pct::text,v.cycle_days,
      coalesce(pr.derived_stage,0)::int AS stage,
      (s.raised_cents-s.refunded_cents)::text AS raised_cents,
      greatest(v.funding_target_cents-s.raised_cents+s.refunded_cents,0)::text AS remaining_cents,
      fr.code AS financial_rule_code,fr.revision AS financial_rule_revision,
      coalesce(sd.shareholder_listing,false) AS shareholder_listing,coalesce(sd.deposit_waived,false) AS deposit_waived,
      sd.stand_in_cents,sd.stand_in_bps,sd.shareholder_share_bps,sd.reserve_share_bps,
      v.estimated_stage_dates AS estimated_stage_dates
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
    },{readOnlySnapshot:true});
  });

  app.get<{Params: {id: string}}>('/api/v1/listings/:id/documents', {schema: {security, params}}, async (req, reply) => {
    const a = await actor(req, pool, verify);
    customer(a);
    reply.header('Cache-Control', 'no-store');
    try {
      return (await pool.query('SELECT public.investor_listing_documents($1,$2) result', [a.id, req.params.id])).rows[0].result;
    } catch (e) {
      const code = (e as {code?: string}).code;
      if (code === 'P0002') throw new ApiError(404, 'not_found');
      if (code === '42501') throw new ApiError(403, 'forbidden');
      throw e;
    }
  });

  app.get<{Querystring:Page}>('/api/v1/me/portfolio', {schema: {security,querystring:pagination}}, async (req, reply) => {
    const party = customer(await actor(req, pool, verify));
    reply.header('Cache-Control', 'no-store');
    // Summary, page and change fingerprint come from a single statement snapshot.
    const limit=Number(req.query.limit??100),offset=Number(req.query.offset??0);
    const result=await pool.query(`WITH own AS MATERIALIZED (${holdings+group}),
      page AS (SELECT h.id,h.status,h.name,h.listing_version_id,h.deal_amount_cents,h.stage,h.contributed_cents,h.refunded_cents,h.contribution_count,h.last_contribution_at
        FROM own h ORDER BY h.last_contribution_at DESC,h.id DESC,h.listing_version_id DESC OFFSET $2 LIMIT $3)
      SELECT coalesce((SELECT jsonb_agg(to_jsonb(p) ORDER BY p.last_contribution_at DESC,p.id DESC,p.listing_version_id DESC) FROM page p),'[]'::jsonb) items,
        (SELECT jsonb_build_object(
          'contributedCents',coalesce(sum(h.contributed_cents::numeric),0)::text,
          'refundedCents',coalesce(sum(h.refunded_cents::numeric),0)::text,
          'holdingCount',count(*)::text,
          'statusCounts',jsonb_build_object(
            'live',(count(*) FILTER (WHERE h.status='live'))::text,
            'completed',(count(*) FILTER (WHERE h.status='completed'))::text,
            'other',(count(*) FILTER (WHERE h.status NOT IN ('live','completed')))::text
          )
        ) FROM own h) summary,
        (SELECT ${digest('h','h.last_contribution_at DESC,h.id DESC,h.listing_version_id DESC')} FROM own h) snapshot`,[party,offset,limit+1]);
    const row=validatePortfolioPage(result.rows[0],limit,offset);
    verifySnapshot(req.query.snapshot,row.snapshot);
    return row;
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
      const holding=validatePortfolioHolding(result.rows[0],req.params.id,version);
      const limit=Number(req.query.limit??100),offset=Number(req.query.offset??0);
      const records=await c.query(`WITH own AS MATERIALIZED (
        SELECT c.id,c.amount_cents::text,c.created_at,c.ledger_transaction_id,coalesce(r.amount_cents,0)::text AS refunded_cents
        FROM contributions c LEFT JOIN LATERAL (SELECT sum(amount_cents) AS amount_cents FROM contribution_refunds WHERE contribution_id=c.id) r ON true
        WHERE c.party_id=$1 AND c.listing_id=$2 AND c.source='investor' AND c.listing_version_id=$5),
        page AS (SELECT o.id,o.amount_cents,o.created_at,o.ledger_transaction_id,o.refunded_cents FROM own o ORDER BY o.created_at DESC,o.id DESC OFFSET $3 LIMIT $4)
        SELECT coalesce((SELECT jsonb_agg(to_jsonb(p) ORDER BY p.created_at DESC,p.id DESC) FROM page p),'[]'::jsonb) items,
          (SELECT ${digest('o','o.created_at DESC,o.id DESC')} FROM own o) snapshot`,
        [party,req.params.id,offset,limit+1,holding.listing_version_id]);
      const row=validatePortfolioContributions(holding,records.rows[0],limit,offset);
      const snapshot=createHash('sha256').update(JSON.stringify(holding)).update(':').update(row.snapshot).digest('hex');
      verifySnapshot(req.query.snapshot,snapshot);
      return {...holding,contributions:row.items,hasMore:row.hasMore,snapshot};
    },{readOnlySnapshot:true});
  });
  app.get<{Params:{id:string};Querystring:{versionId?:string}}>('/api/v1/listings/:id/progress',{schema:{security,params,querystring:progressQuery}},async(req,reply)=>{
    const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
    const version=req.query.versionId;
    try{return (version===undefined?await pool.query('SELECT public.investor_listing_progress($1,$2) result',[a.id,req.params.id]):await pool.query('SELECT public.investor_holding_progress($1,$2,$3) result',[a.id,req.params.id,version])).rows[0].result}catch(e){const code=(e as {code?:string}).code;if(code==='P0002')throw new ApiError(404,'not_found');if(code==='42501')throw new ApiError(403,'forbidden');throw e}
  });
  app.get<{Params:{id:string};Querystring:{versionId?:string}}>('/api/v1/listings/:id/quantities',{schema:{security,params,querystring:progressQuery,response:{200:quantitiesResponse}}},async(req,reply)=>{
    const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
    try{return await readInvestorShipmentQuantities(pool,a.id,req.params.id,req.query.versionId)}
    catch(e){if(e instanceof Error&&e.message===invalidQuantityProjection)throw new ApiError(503,'quantities_unavailable');throw e}
  });
  // A read with a body, so a page of up to 100 cards fits in one request.
  app.post<{Body:{items:QuantityPair[]}}>('/api/v1/listings/quantities',{schema:{security,body:summaryRequest,response:{200:summaryResponse}}},async(req,reply)=>{
    const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
    return readInvestorQuantitySummaries(pool,a.id,req.body.items);
  });
  app.get<{Querystring:{snapshot?:string}}>('/api/v1/me/returns/summary',{schema:{security,querystring:summaryQuery}},async(req,reply)=>{
    const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
    try{
      const result=validatePostedReturnsSummary((await pool.query('SELECT public.investor_posted_returns_summary($1) result',[a.id])).rows[0]?.result);
      verifySnapshot(req.query.snapshot,result.snapshot);
      return result;
    }catch(e){if((e as {code?:string}).code==='42501')throw new ApiError(403,'forbidden');throw e}
  });
  app.get<{Querystring:Page}>('/api/v1/me/returns',{schema:{security,querystring:pagination}},async(req,reply)=>{
    const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
    try{
      const limit=Number(req.query.limit??100);
      const raw=(await pool.query('SELECT public.investor_posted_returns_page($1,$2,$3) result',[a.id,Number(req.query.offset??0),limit])).rows[0]?.result;
      const result=validatePostedReturnsPage(raw,limit);
      verifySnapshot(req.query.snapshot,result.snapshot);
      return result;
    }catch(e){const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'forbidden');if(code==='22023')throw new ApiError(400,'invalid_request');throw e}
  });
  const day={type:'string',pattern:'^\\d{4}-\\d{2}-\\d{2}$'};
  const reportQuery={type:'object',additionalProperties:false,required:['from','through','format'],properties:{from:day,through:day,format:{type:'string',enum:['csv','pdf']}}};
  const MAX_REPORT_ROWS=1000;
  app.get<{Querystring:{from:string;through:string;format:'csv'|'pdf'}}>('/api/v1/me/portfolio/statement',{schema:{security,querystring:reportQuery}},async(req,reply)=>{
    const party=customer(await actor(req,pool,verify));
    reply.header('Cache-Control','no-store');
    const {from,through,format}=req.query;
    if(!validReportDay(from)||!validReportDay(through)||from>through)throw new ApiError(400,'invalid_request');
    const rows=await tx(pool,async c=>{
      const r=await c.query<TradesReportRow>(`WITH own AS MATERIALIZED (${holdings+group})
        SELECT h.id,h.status,h.name,h.listing_version_id,h.stage,h.contributed_cents,h.refunded_cents,h.contribution_count,h.last_contribution_at
        FROM own h
        WHERE h.last_contribution_at >= ($2::date::timestamp AT TIME ZONE 'UTC')
          AND h.last_contribution_at < (($3::date + 1)::timestamp AT TIME ZONE 'UTC')
        ORDER BY h.last_contribution_at DESC,h.id DESC,h.listing_version_id DESC
        LIMIT $4`,[party,from,through,MAX_REPORT_ROWS+1]);
      if(r.rows.length>MAX_REPORT_ROWS)throw new ApiError(422,'statement_too_large');
      return r.rows;
    },{readOnlySnapshot:true});
    let rendered:{sha256:string;bytes:string|Buffer};
    try{rendered=format==='csv'?renderTradesReportCsv(from,through,rows):renderTradesReportPdf(from,through,rows)}
    catch{throw new ApiError(503,'statement_unavailable')}
    reply.header('Content-Type',format==='csv'?'text/csv; charset=utf-8':'application/pdf');
    reply.header('Content-Disposition',`attachment; filename="trades-statement-${from}-${through}.${format}"`);
    reply.header('X-Statement-SHA256',rendered.sha256);
    return reply.send(rendered.bytes);
  });
  app.get<{Querystring:{from:string;through:string;format:'csv'|'pdf'}}>('/api/v1/me/returns/statement',{schema:{security,querystring:reportQuery}},async(req,reply)=>{
    const a=await actor(req,pool,verify);customer(a);
    reply.header('Cache-Control','no-store');
    const {from,through,format}=req.query;
    if(!validReportDay(from)||!validReportDay(through)||from>through)throw new ApiError(400,'invalid_request');
    let rows:ReturnsReportRow[];
    try{
      rows=await tx(pool,async c=>{
        const collected:ReturnsReportRow[]=[];
        const pageSize=100;
        for(let offset=0;offset<MAX_REPORT_ROWS;offset+=pageSize){
          const raw=(await c.query('SELECT public.investor_posted_returns_page($1,$2,$3) result',[a.id,offset,pageSize])).rows[0]?.result;
          const page=validatePostedReturnsPage(raw,pageSize);
          for(const item of page.items as ReturnsReportRow[]){
            const dayStr=String(item.posted_at).slice(0,10);
            if(dayStr>=from&&dayStr<=through){
              collected.push(item);
              if(collected.length>MAX_REPORT_ROWS)throw new ApiError(422,'statement_too_large');
            }
          }
          if(!page.hasMore)return collected;
        }
        throw new ApiError(422,'statement_too_large');
      },{readOnlySnapshot:true});
    }catch(e){
      if(e instanceof ApiError)throw e;
      const code=(e as {code?:string}).code;
      if(code==='42501')throw new ApiError(403,'forbidden');
      if(code==='22023')throw new ApiError(400,'invalid_request');
      throw e;
    }
    let rendered:{sha256:string;bytes:string|Buffer};
    try{rendered=format==='csv'?renderReturnsReportCsv(from,through,rows):renderReturnsReportPdf(from,through,rows)}
    catch{throw new ApiError(503,'statement_unavailable')}
    reply.header('Content-Type',format==='csv'?'text/csv; charset=utf-8':'application/pdf');
    reply.header('Content-Disposition',`attachment; filename="returns-statement-${from}-${through}.${format}"`);
    reply.header('X-Statement-SHA256',rendered.sha256);
    return reply.send(rendered.bytes);
  });
}
