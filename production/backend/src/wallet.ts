import {apiErrorResponse,adminTreasuryResponses} from './admin-read-contracts.js';
import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,customer,staff,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
const security=[{bearerAuth:[]}];
// Exact SQL projections from 070_investor_withdrawal_review and 055_withdrawal_management.
const string={type:'string'};
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}
const bool={type:'boolean'};
const version={type:'integer',minimum:1};
const object=(properties:Record<string,unknown>)=>({type:'object',required:Object.keys(properties),properties,additionalProperties:false});
const errors=Object.fromEntries([400,401,403,404,409,422,429,500,503].map(code=>[code,apiErrorResponse]));
const receipt={id:string,status:{type:'string',enum:['pending','review','approved','rejected']},version,replayed:bool};
const withdrawalOptionsResponse={200:object({requestEnabled:bool,externalPayoutEnabled:{type:'boolean',enum:[false]},maxAmountCents:{type:'string',pattern:'^[0-9]+$'},banks:{type:'array',items:object({id:string,bank_name:string,account_last_four:{type:'string',nullable:true},version,is_default:bool})},hasMoreBanks:bool}),...errors};
const reviewedWithdrawalResponse={200:object(receipt),201:object({...receipt,ownerApprovalRequired:bool}),...errors};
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
 app.get<{Querystring:{limit?:string;before?:string;kind?:string;direction?:string}}>('/api/v1/me/wallet/transactions',{schema:{security,querystring:{type:'object',additionalProperties:false,properties:{kind:{type:'string',minLength:1,maxLength:100},direction:{type:'string',enum:['credit','debit']},limit:{type:'string',pattern:'^(?:[1-9]|[1-9][0-9]|100)$'},before:{type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'}}}}},async(req,reply)=>{
 const a=await actor(req,pool,verify);const p=customer(a);reply.header('Cache-Control','no-store');
 const limit=Number(req.query.limit??50);
 const r=await pool.query("SELECT t.id,t.kind,t.posted_at,sum(e.amount_cents)::text AS amount_cents,la.kind AS account_kind FROM ledger_entries e JOIN ledger_accounts la ON la.id=e.account_id JOIN ledger_transactions t ON t.id=e.transaction_id WHERE la.party_id=$1 AND la.kind='wallet' AND t.status='posted' AND ($2::uuid IS NULL OR t.id<$2::uuid) AND ($4::text IS NULL OR t.kind=$4) GROUP BY t.id,t.kind,t.posted_at,la.kind HAVING ($5::text IS NULL OR ($5='credit' AND sum(e.amount_cents)>0) OR ($5='debit' AND sum(e.amount_cents)<0)) ORDER BY t.id DESC LIMIT $3",[p,req.query.before??null,limit+1,req.query.kind??null,req.query.direction??null]);
 return {items:r.rows.slice(0,limit),nextCursor:r.rows.length>limit?r.rows[limit-1].id:null};
 });
 app.get<{Querystring:{before?:string}}>('/api/v1/me/wallet/top-ups',{schema:{security,querystring:{type:'object',additionalProperties:false,properties:{before:uuid}}}},async(req,reply)=>{
 const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
 try{return (await pool.query('SELECT public.investor_top_up_history_page($1,$2) result',[a.id,req.query.before??null])).rows[0].result}catch(e){const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'forbidden');if(code==='P0002')throw new ApiError(404,'not_found');throw e}
 });
 const fail=(e:unknown):never=>{const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'withdrawal_forbidden');if(code==='P0002')throw new ApiError(404,'not_found');if(code==='55000')throw new ApiError(503,'financial_execution_disabled');if(code==='22023')throw new ApiError(400,'invalid_request');if(['P0001','40001','23505','40P01','55P03'].includes(code??''))throw new ApiError(409,'withdrawal_rejected');throw e};
 app.get('/api/v1/me/withdrawals/options',{schema:{security,response:withdrawalOptionsResponse}},async(req,reply)=>{
 const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
 try{return (await pool.query('SELECT public.investor_withdrawal_options($1) result',[a.id])).rows[0].result}catch(e){fail(e)}
 });
 app.post<{Body:{bankAccountId:string;bankVersion:number;amountCents:string}}>('/api/v1/me/withdrawals/reviewed',{schema:{security,response:reviewedWithdrawalResponse,body:{type:'object',additionalProperties:false,required:['bankAccountId','bankVersion','amountCents'],properties:{bankAccountId:uuid,bankVersion:{type:'integer',minimum:1,maximum:2147483647},amountCents:{type:'string',pattern:'^[1-9][0-9]{0,9}$'}}}}},async(req,reply)=>{
 const a=await actor(req,pool,verify);customer(a);const key=req.headers['idempotency-key'];if(typeof key!=='string'||!/^[A-Za-z0-9_.:-]{1,100}$/.test(key))throw new ApiError(400,'idempotency_key_required');
 const result=await tx(pool,async c=>{try{return (await c.query('SELECT public.investor_withdrawal_reviewed($1,$2,$3,$4,$5) result',[a.id,req.body.bankAccountId,req.body.bankVersion,req.body.amountCents,key])).rows[0].result}catch(e){fail(e)}});return reply.code(result.replayed?200:201).send(result);
 });
 app.post<{Body:{bankAccountId:string;amountCents:string}}>('/api/v1/me/withdrawals',{schema:{security,body:{type:'object',additionalProperties:false,required:['bankAccountId','amountCents'],properties:{bankAccountId:uuid,amountCents:{type:'string',pattern:'^[1-9][0-9]{0,9}$'}}}}},async(req,reply)=>{
 const a=await actor(req,pool,verify);customer(a);const key=req.headers['idempotency-key'];if(typeof key!=='string'||!/^[A-Za-z0-9_.:-]{1,100}$/.test(key))throw new ApiError(400,'idempotency_key_required');
 const result=await tx(pool,async c=>{try{return (await c.query('SELECT public.withdrawal_request($1,$2,$3,$4) result',[a.id,req.body.bankAccountId,req.body.amountCents,key])).rows[0].result}catch(e){fail(e)}});return reply.code(result.replayed?200:201).send(result);
 });
 for(const isStaff of [false,true])app.get<{Querystring:{offset?:string}}>(isStaff?'/api/v1/staff/withdrawals':'/api/v1/me/withdrawals',{schema:{security,...(isStaff?{response:adminTreasuryResponses.withdrawalList}:{}),querystring:{type:'object',additionalProperties:false,properties:{offset:{type:'string',pattern:'^(?:0|[1-9][0-9]{0,4}|100000)$'}}}}},async(req,reply)=>{const a=await actor(req,pool,verify);if(isStaff)staff(a,'treasury.manage');else customer(a);reply.header('Cache-Control','no-store');try{return (await pool.query('SELECT public.withdrawal_list($1,$2,$3) result',[a.id,isStaff,Number(req.query.offset??0)])).rows[0].result}catch(e){fail(e)}});
 app.post<{Params:{id:string};Body:{version:number;action:string;reason:string}}>('/api/v1/staff/withdrawals/:id/decision',{schema:{security,response:adminTreasuryResponses.withdrawalDecision,params:{type:'object',required:['id'],properties:{id:uuid}},body:{type:'object',additionalProperties:false,required:['version','action','reason'],properties:{version:{type:'integer',minimum:1},action:{type:'string',enum:['finance_approve','owner_approve','reject']},reason:{type:'string',minLength:1,maxLength:1000}}}}},async req=>{const a=await actor(req,pool,verify);staff(a,'treasury.manage');return tx(pool,async c=>{try{return (await c.query('SELECT public.withdrawal_decide($1,$2,$3,$4,$5) result',[a.id,req.params.id,req.body.version,req.body.action,req.body.reason])).rows[0].result}catch(e){fail(e)}})});
}
};
const bool={type:'boolean'};
const version={type:'integer',minimum:1};
const object=(properties:Record<string,unknown>)=>({type:'object',required:Object.keys(properties),properties,additionalProperties:false});
const errors=Object.fromEntries([400,401,403,404,409,422,429,500,503].map(code=>[code,apiErrorResponse]));
const receipt={id:string,status:{type:'string',enum:['pending','review','approved','rejected']},version,replayed:bool};
const withdrawalOptionsResponse={200:object({requestEnabled:bool,externalPayoutEnabled:{type:'boolean',enum:[false]},maxAmountCents:{type:'string',pattern:'^[0-9]+$'},banks:{type:'array',items:object({id:string,bank_name:string,account_last_four:{type:'string',nullable:true},version,is_default:bool})},hasMoreBanks:bool}),...errors};
const reviewedWithdrawalResponse={200:object(receipt),201:object({...receipt,ownerApprovalRequired:bool}),...errors};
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
 app.get<{Querystring:{limit?:string;before?:string;kind?:string;direction?:string}}>('/api/v1/me/wallet/transactions',{schema:{security,querystring:{type:'object',additionalProperties:false,properties:{kind:{type:'string',minLength:1,maxLength:100},direction:{type:'string',enum:['credit','debit']},limit:{type:'string',pattern:'^(?:[1-9]|[1-9][0-9]|100)$'},before:{type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'}}}}},async(req,reply)=>{
 const a=await actor(req,pool,verify);const p=customer(a);reply.header('Cache-Control','no-store');
 const limit=Number(req.query.limit??50);
 const r=await pool.query("SELECT t.id,t.kind,t.posted_at,sum(e.amount_cents)::text AS amount_cents,la.kind AS account_kind FROM ledger_entries e JOIN ledger_accounts la ON la.id=e.account_id JOIN ledger_transactions t ON t.id=e.transaction_id WHERE la.party_id=$1 AND la.kind='wallet' AND t.status='posted' AND ($2::uuid IS NULL OR t.id<$2::uuid) AND ($4::text IS NULL OR t.kind=$4) GROUP BY t.id,t.kind,t.posted_at,la.kind HAVING ($5::text IS NULL OR ($5='credit' AND sum(e.amount_cents)>0) OR ($5='debit' AND sum(e.amount_cents)<0)) ORDER BY t.id DESC LIMIT $3",[p,req.query.before??null,limit+1,req.query.kind??null,req.query.direction??null]);
 return {items:r.rows.slice(0,limit),nextCursor:r.rows.length>limit?r.rows[limit-1].id:null};
 });
 app.get<{Querystring:{before?:string}}>('/api/v1/me/wallet/top-ups',{schema:{security,querystring:{type:'object',additionalProperties:false,properties:{before:uuid}}}},async(req,reply)=>{
 const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
 try{return (await pool.query('SELECT public.investor_top_up_history_page($1,$2) result',[a.id,req.query.before??null])).rows[0].result}catch(e){const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'forbidden');if(code==='P0002')throw new ApiError(404,'not_found');throw e}
 });
 const fail=(e:unknown):never=>{const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'withdrawal_forbidden');if(code==='P0002')throw new ApiError(404,'not_found');if(code==='55000')throw new ApiError(503,'financial_execution_disabled');if(code==='22023')throw new ApiError(400,'invalid_request');if(['P0001','40001','23505','40P01','55P03'].includes(code??''))throw new ApiError(409,'withdrawal_rejected');throw e};
 app.get('/api/v1/me/withdrawals/options',{schema:{security,response:withdrawalOptionsResponse}},async(req,reply)=>{
 const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
 try{return (await pool.query('SELECT public.investor_withdrawal_options($1) result',[a.id])).rows[0].result}catch(e){fail(e)}
 });
 app.post<{Body:{bankAccountId:string;bankVersion:number;amountCents:string}}>('/api/v1/me/withdrawals/reviewed',{schema:{security,response:reviewedWithdrawalResponse,body:{type:'object',additionalProperties:false,required:['bankAccountId','bankVersion','amountCents'],properties:{bankAccountId:uuid,bankVersion:{type:'integer',minimum:1,maximum:2147483647},amountCents:{type:'string',pattern:'^[1-9][0-9]{0,9}$'}}}}},async(req,reply)=>{
 const a=await actor(req,pool,verify);customer(a);const key=req.headers['idempotency-key'];if(typeof key!=='string'||!/^[A-Za-z0-9_.:-]{1,100}$/.test(key))throw new ApiError(400,'idempotency_key_required');
 const result=await tx(pool,async c=>{try{return (await c.query('SELECT public.investor_withdrawal_reviewed($1,$2,$3,$4,$5) result',[a.id,req.body.bankAccountId,req.body.bankVersion,req.body.amountCents,key])).rows[0].result}catch(e){fail(e)}});return reply.code(result.replayed?200:201).send(result);
 });
 app.post<{Body:{bankAccountId:string;amountCents:string}}>('/api/v1/me/withdrawals',{schema:{security,body:{type:'object',additionalProperties:false,required:['bankAccountId','amountCents'],properties:{bankAccountId:uuid,amountCents:{type:'string',pattern:'^[1-9][0-9]{0,9}$'}}}}},async(req,reply)=>{
 const a=await actor(req,pool,verify);customer(a);const key=req.headers['idempotency-key'];if(typeof key!=='string'||!/^[A-Za-z0-9_.:-]{1,100}$/.test(key))throw new ApiError(400,'idempotency_key_required');
 const result=await tx(pool,async c=>{try{return (await c.query('SELECT public.withdrawal_request($1,$2,$3,$4) result',[a.id,req.body.bankAccountId,req.body.amountCents,key])).rows[0].result}catch(e){fail(e)}});return reply.code(result.replayed?200:201).send(result);
 });
 for(const isStaff of [false,true])app.get<{Querystring:{offset?:string}}>(isStaff?'/api/v1/staff/withdrawals':'/api/v1/me/withdrawals',{schema:{security,...(isStaff?{response:adminTreasuryResponses.withdrawalList}:{}),querystring:{type:'object',additionalProperties:false,properties:{offset:{type:'string',pattern:'^(?:0|[1-9][0-9]{0,4}|100000)$'}}}}},async(req,reply)=>{const a=await actor(req,pool,verify);if(isStaff)staff(a,'treasury.manage');else customer(a);reply.header('Cache-Control','no-store');try{return (await pool.query('SELECT public.withdrawal_list($1,$2,$3) result',[a.id,isStaff,Number(req.query.offset??0)])).rows[0].result}catch(e){fail(e)}});
 app.post<{Params:{id:string};Body:{version:number;action:string;reason:string}}>('/api/v1/staff/withdrawals/:id/decision',{schema:{security,response:adminTreasuryResponses.withdrawalDecision,params:{type:'object',required:['id'],properties:{id:uuid}},body:{type:'object',additionalProperties:false,required:['version','action','reason'],properties:{version:{type:'integer',minimum:1},action:{type:'string',enum:['finance_approve','owner_approve','reject']},reason:{type:'string',minLength:1,maxLength:1000}}}}},async req=>{const a=await actor(req,pool,verify);staff(a,'treasury.manage');return tx(pool,async c=>{try{return (await c.query('SELECT public.withdrawal_decide($1,$2,$3,$4,$5) result',[a.id,req.params.id,req.body.version,req.body.action,req.body.reason])).rows[0].result}catch(e){fail(e)}})});
}
