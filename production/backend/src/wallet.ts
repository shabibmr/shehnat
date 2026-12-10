import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,customer,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
const security=[{bearerAuth:[]}];
export function registerWallet(app:FastifyInstance,pool:Pool,verify:Verify){
 app.get('/api/v1/me/wallet',{schema:{security}},async(req,reply)=>{
 const a=await actor(req,pool,verify);const p=customer(a);reply.header('Cache-Control','no-store');
 return tx(pool,async c=>{
 const r=await c.query("SELECT la.kind,coalesce(b.balance_cents,0)::text AS balance_cents FROM ledger_accounts la LEFT JOIN ledger_balances b ON b.account_id=la.id WHERE la.party_id=$1 AND la.kind IN ('wallet','withdrawal_hold','compliance_hold') ORDER BY la.kind",[p]);
 const by=new Map(r.rows.map(x=>[x.kind,x.balance_cents]));
 if(!by.has('wallet'))throw new ApiError(409,'wallet_not_provisioned');
 const restricted=(await c.query("SELECT EXISTS(SELECT 1 FROM parties WHERE id=$1 AND (status<>'active' OR kyc_status<>'approved')) OR EXISTS(SELECT 1 FROM party_restrictions WHERE party_id=$1 AND restriction_type IN ('wallet_hold','account_suspension','withdrawal_block') AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now()) AND released_at IS NULL) AS blocked",[p])).rows[0].blocked;
 const fundingEnabled=(await c.query('SELECT internal_funding_enabled() enabled')).rows[0].enabled;
 return {currency:'USD',walletBalanceCents:by.get('wallet'),withdrawalHoldCents:by.get('withdrawal_hold')??'0',complianceHoldCents:by.get('compliance_hold')??'0',withdrawalRestricted:restricted,financialExecutionEnabled:fundingEnabled===true};
 });
 });
 app.get<{Querystring:{limit?:string;before?:string;kind?:string;direction?:string}}>('/api/v1/me/wallet/transactions',{schema:{security,querystring:{type:'object',additionalProperties:false,properties:{kind:{type:'string',minLength:1,maxLength:100},direction:{type:'string',enum:['credit','debit']},limit:{type:'string',pattern:'^(?:[1-9]|[1-9][0-9]|100),before:{type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'}}}}},async(req,reply)=>{
 const a=await actor(req,pool,verify);const p=customer(a);reply.header('Cache-Control','no-store');
 const limit=Number(req.query.limit??50);
 const r=await pool.query("SELECT t.id,t.kind,t.posted_at,e.amount_cents::text AS amount_cents,la.kind AS account_kind FROM ledger_entries e JOIN ledger_accounts la ON la.id=e.account_id JOIN ledger_transactions t ON t.id=e.transaction_id WHERE la.party_id=$1 AND la.kind='wallet' AND t.status='posted' AND ($2::uuid IS NULL OR t.id<$2::uuid) AND ($4::text IS NULL OR t.kind=$4) AND ($5::text IS NULL OR ($5='credit' AND e.amount_cents>0) OR ($5='debit' AND e.amount_cents<0)) ORDER BY t.id DESC LIMIT $3",[p,req.query.before??null,limit+1,req.query.kind??null,req.query.direction??null]);
 return {items:r.rows.slice(0,limit),nextCursor:r.rows.length>limit?r.rows[limit-1].id:null};
 });
}
},before:{type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'}}}}},async(req,reply)=>{
 const a=await actor(req,pool,verify);const p=customer(a);reply.header('Cache-Control','no-store');
 const limit=req.query.limit??50;
 const r=await pool.query("SELECT t.id,t.kind,t.posted_at,e.amount_cents::text AS amount_cents,la.kind AS account_kind FROM ledger_entries e JOIN ledger_accounts la ON la.id=e.account_id JOIN ledger_transactions t ON t.id=e.transaction_id WHERE la.party_id=$1 AND la.kind='wallet' AND t.status='posted' AND ($2::uuid IS NULL OR t.id<$2::uuid) AND ($4::text IS NULL OR t.kind=$4) AND ($5::text IS NULL OR ($5='credit' AND e.amount_cents>0) OR ($5='debit' AND e.amount_cents<0)) ORDER BY t.id DESC LIMIT $3",[p,req.query.before??null,limit+1,req.query.kind??null,req.query.direction??null]);
 return {items:r.rows.slice(0,limit),nextCursor:r.rows.length>limit?r.rows[limit-1].id:null};
 });
}
