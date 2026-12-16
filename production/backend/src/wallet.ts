import {walletPeriodSql} from './wallet-period.js';
import {renderWalletStatementCsv} from './a07-wallet-statement-export.js';
import {renderWalletStatementPdf} from './a07-wallet-statement-pdf.js';
import {apiErrorResponse,adminTreasuryResponses} from './admin-read-contracts.js';
import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,customer,staff,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
import {validateBankingReceipt,validateBankingInput} from './bank-accounts.js';
const security=[{bearerAuth:[]}];
// Exact SQL projections from 070_investor_withdrawal_review and 055_withdrawal_management.
const string={type:'string'};
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const bool={type:'boolean'};
const version={type:'integer',minimum:1};
const object=(properties:Record<string,unknown>)=>({type:'object',required:Object.keys(properties),properties,additionalProperties:false});
const errors=Object.fromEntries([400,401,403,404,409,422,429,500,503].map(code=>[code,apiErrorResponse]));
const receipt={id:string,status:{type:'string',enum:['pending','review','approved','rejected','processing','paid','failed','cancelled']},version,replayed:bool};
const withdrawalOptionsResponse={200:object({requestEnabled:bool,externalPayoutEnabled:{type:'boolean',enum:[false]},maxAmountCents:{type:'string',pattern:'^[0-9]+$'},banks:{type:'array',items:object({id:string,bank_name:string,account_last_four:{type:'string',nullable:true},version,is_default:bool})},hasMoreBanks:bool}),...errors};
const reviewedWithdrawalResponse={200:object(receipt),201:object({...receipt,ownerApprovalRequired:bool}),...errors};
const cents={type:'string',pattern:'^-?[0-9]+$'};
const day={type:'string',format:'date'};
const timestamp={type:'string',format:'date-time'};
const periodSummary=object({
 from:day,through:day,currency:{type:'string',enum:['USD']},asOf:timestamp,
 openingCents:cents,creditsCents:cents,debitsCents:cents,closingCents:cents,
 withdrawalHoldCents:cents,complianceHoldCents:cents,journalCount:{type:'string',pattern:'^[0-9]+$'},
 snapshot:{type:'string',pattern:'^[0-9a-f]{64}$'}
});
const transactionsResponse={200:{type:'object',additionalProperties:false,required:['items','nextCursor'],properties:{
 items:{type:'array',items:object({id:uuid,kind:string,posted_at:timestamp,amount_cents:cents,account_kind:{type:'string',enum:['wallet']}})},
 nextCursor:{...uuid,nullable:true},summary:periodSummary
}},...errors};
const STATEMENT_PAGE=100,STATEMENT_MAX_PAGES=50;
const validStatementDay=(v:string)=>/^\d{4}-\d{2}-\d{2}$/.test(v)&&!v.startsWith('0000')&&
 Number.isFinite(Date.parse(v))&&new Date(v).toISOString().slice(0,10)===v;
export function registerWallet(app:FastifyInstance,pool:Pool,verify:Verify){
 const activityItem=object({
   id:uuid,kind:{type:'string',enum:['wallet','top_up_request','withdrawal_request','inbox']},
   occurred_at:{type:'string',format:'date-time'},
   amount_cents:{type:'string',pattern:'^-?[0-9]+$',nullable:true}
 });
 app.get('/api/v1/me/activity',{schema:{security,response:{
   200:object({items:{type:'array',maxItems:20,items:activityItem}}),...errors
 }}},async(req,reply)=>{
   const a=await actor(req,pool,verify);
   customer(a);
   reply.header('Cache-Control','no-store');
   try{
     const result=await pool.query('SELECT public.investor_recent_activity($1) result',[a.id]);
     return result.rows[0].result;
   }catch(e){
     if((e as {code?:string}).code==='42501')throw new ApiError(403,'customer_required');
     throw e;
   }
 });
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
 app.get<{Querystring:{limit?:string;before?:string;kind?:string;direction?:string;from?:string;through?:string}}>('/api/v1/me/wallet/transactions',{schema:{security,response:transactionsResponse,querystring:{type:'object',additionalProperties:false,properties:{from:{type:'string',format:'date'},through:{type:'string',format:'date'},kind:{type:'string',minLength:1,maxLength:100},direction:{type:'string',enum:['credit','debit']},limit:{type:'string',pattern:'^(?:[1-9]|[1-9][0-9]|100)$'},before:{type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'}}}}},async(req,reply)=>{
 const a=await actor(req,pool,verify);const p=customer(a);reply.header('Cache-Control','no-store');
 const limit=Number(req.query.limit??50);
 const {from,through}=req.query;
 const validDay=(v:string)=>/^\d{4}-\d{2}-\d{2}$/.test(v)&&!v.startsWith('0000')&&
   Number.isFinite(Date.parse(v))&&new Date(v).toISOString().slice(0,10)===v;
 if((from!==undefined||through!==undefined)&&
    (!from||!through||!validDay(from)||!validDay(through)||from>through)){
   throw new ApiError(400,'invalid_request');
 }
 if(from && through){
   const {rows:[period]}=await pool.query(walletPeriodSql,
     [p,req.query.before??null,limit+1,req.query.kind??null,req.query.direction??null,from,through]);
   if(!period?.provisioned)throw new ApiError(409,'wallet_not_provisioned');
   const items=period.items.slice(0,limit);
   return {items,nextCursor:period.items.length>limit?items[limit-1].id:null,
     summary:{...period.summary,from,through,currency:'USD'}};
 }
 const r=await pool.query("SELECT t.id,t.kind,t.posted_at,sum(e.amount_cents)::text AS amount_cents,la.kind AS account_kind FROM ledger_entries e JOIN ledger_accounts la ON la.id=e.account_id JOIN ledger_transactions t ON t.id=e.transaction_id WHERE la.party_id=$1 AND la.kind='wallet' AND t.status='posted' AND ($2::uuid IS NULL OR t.id<$2::uuid) AND ($4::text IS NULL OR t.kind=$4) AND ($6::date IS NULL OR t.posted_at>=($6::date::timestamp AT TIME ZONE 'UTC')) AND ($7::date IS NULL OR t.posted_at<(($7::date+1)::timestamp AT TIME ZONE 'UTC')) GROUP BY t.id,t.kind,t.posted_at,la.kind HAVING ($5::text IS NULL OR ($5='credit' AND sum(e.amount_cents)>0) OR ($5='debit' AND sum(e.amount_cents)<0)) ORDER BY t.id DESC LIMIT $3",[p,req.query.before??null,limit+1,req.query.kind??null,req.query.direction??null,from??null,through??null]);
 return {items:r.rows.slice(0,limit),nextCursor:r.rows.length>limit?r.rows[limit-1].id:null};
 });
 // Own wallet statement download. Every page is read in one REPEATABLE READ READ ONLY
 // snapshot from the same actor-scoped, unfiltered period read, and the reconciling
 // serializer fails closed unless the pages are complete and add up to the summary.
 // Bounded to STATEMENT_MAX_PAGES pages of 100 journals; larger periods return 422.
 app.get<{Querystring:{from:string;through:string;format:'csv'|'pdf'}}>('/api/v1/me/wallet/statement',{schema:{security,querystring:{type:'object',additionalProperties:false,required:['from','through','format'],properties:{from:day,through:day,format:{type:'string',enum:['csv','pdf']}}}}},async(req,reply)=>{
 const a=await actor(req,pool,verify);const p=customer(a);reply.header('Cache-Control','no-store');
 const {from,through,format}=req.query;
 if(!validStatementDay(from)||!validStatementDay(through)||from>through)throw new ApiError(400,'invalid_request');
 const pages=await tx(pool,async c=>{
  const read:Parameters<typeof renderWalletStatementCsv>[0][number][]=[];let before:string|null=null;
  for(let n=0;n<STATEMENT_MAX_PAGES;n++){
   type Period={provisioned:boolean;items:{id:string;kind:string;posted_at:string;amount_cents:string;account_kind:string}[];summary:Record<string,string>};
   const period:Period|undefined=(await c.query<Period>(walletPeriodSql,[p,before,STATEMENT_PAGE+1,null,null,from,through])).rows[0];
   if(!period?.provisioned)throw new ApiError(409,'wallet_not_provisioned');
   if(n===0&&BigInt(period.summary.journalCount)>BigInt(STATEMENT_MAX_PAGES*STATEMENT_PAGE))throw new ApiError(422,'statement_too_large');
   const items=period.items.slice(0,STATEMENT_PAGE);
   const nextCursor:string|null=period.items.length>STATEMENT_PAGE?items[STATEMENT_PAGE-1].id:null;
   read.push({items,nextCursor,summary:{...period.summary,from,through,currency:'USD'} as Parameters<typeof renderWalletStatementCsv>[0][number]['summary']});
   if(nextCursor===null)return read;
   before=nextCursor;
  }
  throw new ApiError(422,'statement_too_large');
 },{readOnlySnapshot:true});
 let rendered:{sha256:string;bytes:string|Buffer};
 try{rendered=format==='csv'?renderWalletStatementCsv(pages):renderWalletStatementPdf(pages)}
 catch{throw new ApiError(503,'statement_unavailable')}
 reply.header('Content-Type',format==='csv'?'text/csv; charset=utf-8':'application/pdf');
 reply.header('Content-Disposition',`attachment; filename="wallet-statement-${from}-${through}.${format}"`);
 reply.header('X-Statement-SHA256',rendered.sha256);
 return reply.send(rendered.bytes);
 });
 app.get<{Querystring:{before?:string}}>('/api/v1/me/wallet/top-ups',{schema:{security,querystring:{type:'object',additionalProperties:false,properties:{before:uuid}}}},async(req,reply)=>{
 reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);customer(a);
 try{return (await pool.query('SELECT public.investor_top_up_history_page($1,$2) result',[a.id,req.query.before??null])).rows[0].result}catch(e){const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'forbidden');if(code==='P0002')throw new ApiError(404,'not_found');throw e}
 });
 const fail=(e:unknown):never=>{const code=(e as {code?:string}).code,message=(e as {message?:string}).message??'';if(code==='42501')throw new ApiError(403,message==='independent_approval_required'?message:'withdrawal_forbidden');if(code==='P0002')throw new ApiError(404,'not_found');if(code==='55000')throw new ApiError(503,'financial_execution_disabled');if(code==='22023')throw new ApiError(400,'invalid_request');if(['P0001','40001','23505','40P01','55P03'].includes(code??''))throw new ApiError(409,'withdrawal_rejected');throw e};
 app.get('/api/v1/me/withdrawals/options',{schema:{security,response:withdrawalOptionsResponse}},async(req,reply)=>{
 const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
 try{return (await pool.query('SELECT public.investor_withdrawal_options($1) result',[a.id])).rows[0].result}catch(e){fail(e)}
 });
 app.get<{Querystring:{after?:string}}>('/api/v1/me/withdrawals/options/page',{schema:{security,querystring:{type:'object',additionalProperties:false,properties:{after:uuid}},response:{200:object({...withdrawalOptionsResponse[200].properties,nextBankCursor:{type:'string',nullable:true}}),...errors}}},async(req,reply)=>{
 const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
 try{return (await pool.query('SELECT public.investor_withdrawal_options_page($1,$2) result',[a.id,req.query.after??null])).rows[0].result}catch(e){fail(e)}
 });
 // Read-only receipt discovery, deliberately separate from command replay.
 app.post<{Body:{bankAccountId:string;bankVersion:number;amountCents:string}}>('/api/v1/me/withdrawals/outcome',{schema:{security,response:{200:object({
  state:{type:'string',enum:['unresolved','recorded']},executionAuthorized:{type:'boolean',enum:[false]},
  receipt:{...object({id:uuid,status:receipt.status,version}),nullable:true}
 }),...errors},body:{type:'object',additionalProperties:false,required:['bankAccountId','bankVersion','amountCents'],properties:{bankAccountId:uuid,bankVersion:{type:'integer',minimum:1,maximum:2147483647},amountCents:{type:'string',pattern:'^[1-9][0-9]{0,9}$'}}}}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);customer(a);
  const key=req.headers['idempotency-key'];if(typeof key!=='string'||!/^[A-Za-z0-9_.:-]{1,100}$/.test(key))throw new ApiError(400,'idempotency_key_required');
  try{return (await pool.query('SELECT public.investor_withdrawal_outcome($1,$2,$3,$4,$5) result',[a.id,req.body.bankAccountId,req.body.bankVersion,req.body.amountCents,key])).rows[0].result}catch(e){fail(e)}
 });
 app.post<{Body:{bankAccountId:string;bankVersion:number;amountCents:string}}>('/api/v1/me/withdrawals/reviewed',{schema:{security,response:reviewedWithdrawalResponse,body:{type:'object',additionalProperties:false,required:['bankAccountId','bankVersion','amountCents'],properties:{bankAccountId:uuid,bankVersion:{type:'integer',minimum:1,maximum:2147483647},amountCents:{type:'string',pattern:'^[1-9][0-9]{0,9}$'}}}}},async(req,reply)=>{
 reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);customer(a);const key=req.headers['idempotency-key'];if(typeof key!=='string'||!/^[A-Za-z0-9_.:-]{1,100}$/.test(key))throw new ApiError(400,'idempotency_key_required');
 const result=await tx(pool,async c=>{try{const result=validateBankingReceipt((await c.query('SELECT public.investor_withdrawal_reviewed($1,$2,$3,$4,$5) result',[a.id,req.body.bankAccountId,req.body.bankVersion,req.body.amountCents,key])).rows[0].result,receipt.status.enum);if(!result.replayed&&(result.status!=='pending'||result.version!==1||typeof result.ownerApprovalRequired!=='boolean'))throw new ApiError(503,'invalid_banking_receipt');return result}catch(e){fail(e)}});return reply.code(result.replayed?200:201).send(result);
 });
 app.post<{Body:{bankAccountId:string;amountCents:string}}>('/api/v1/me/withdrawals',{schema:{security,body:{type:'object',additionalProperties:false,required:['bankAccountId','amountCents'],properties:{bankAccountId:uuid,amountCents:{type:'string',pattern:'^[1-9][0-9]{0,9}$'}}}}},async(req,reply)=>{
 reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);customer(a);const key=req.headers['idempotency-key'];if(typeof key!=='string'||!/^[A-Za-z0-9_.:-]{1,100}$/.test(key))throw new ApiError(400,'idempotency_key_required');
 const result=await tx(pool,async c=>{try{const result=validateBankingReceipt((await c.query('SELECT public.withdrawal_request($1,$2,$3,$4) result',[a.id,req.body.bankAccountId,req.body.amountCents,key])).rows[0].result,receipt.status.enum);if(!result.replayed&&(result.status!=='pending'||result.version!==1||typeof result.ownerApprovalRequired!=='boolean'))throw new ApiError(503,'invalid_banking_receipt');return result}catch(e){fail(e)}});return reply.code(result.replayed?200:201).send(result);
 });
 for(const isStaff of [false,true])app.get<{Querystring:{offset?:string}}>(isStaff?'/api/v1/staff/withdrawals':'/api/v1/me/withdrawals',{schema:{security,...(isStaff?{response:adminTreasuryResponses.withdrawalList}:{}),querystring:{type:'object',additionalProperties:false,properties:{offset:{type:'string',pattern:'^(?:0|[1-9][0-9]{0,4}|100000)$'}}}}},async(req,reply)=>{const a=await actor(req,pool,verify);if(isStaff)staff(a,'treasury.manage');else customer(a);reply.header('Cache-Control','no-store');try{
  // Staff and customer histories have distinct authorization and projections.
  // The customer function returns only owned, masked records and confirmed payout metadata.
  if(isStaff)return (await pool.query('SELECT public.withdrawal_list($1,$2,$3) result',[a.id,true,Number(req.query.offset??0)])).rows[0].result;
  return (await pool.query('SELECT public.investor_withdrawal_history($1,$2) result',[a.id,Number(req.query.offset??0)])).rows[0].result;
 }catch(e){fail(e)}});
 app.post<{Params:{id:string};Body:{version:number;action:string;reason:string}}>('/api/v1/staff/withdrawals/:id/decision',{schema:{security,response:adminTreasuryResponses.withdrawalDecision,params:{type:'object',required:['id'],properties:{id:uuid}},body:{type:'object',additionalProperties:false,required:['version','action','reason'],properties:{version:{type:'integer',minimum:1},action:{type:'string',enum:['finance_approve','owner_approve','reject','cancel']},reason:{type:'string',minLength:1,maxLength:1000}}}}},async req=>{const a=await actor(req,pool,verify);staff(a,'treasury.manage');return tx(pool,async c=>{try{validateBankingInput([req.body.reason],undefined,req.body.version);return validateBankingReceipt((await c.query('SELECT public.withdrawal_decide($1,$2,$3,$4,$5) result',[a.id,req.params.id,req.body.version,req.body.action,req.body.reason])).rows[0].result,receipt.status.enum,req.params.id,false)}catch(e){fail(e)}})});
 app.get<{Params:{id:string}}>('/api/v1/staff/withdrawals/:id/approval-history',{schema:{security,response:adminTreasuryResponses.withdrawalAudit,params:{type:'object',required:['id'],properties:{id:uuid}}}},async(req,reply)=>{const a=await actor(req,pool,verify);staff(a,'treasury.manage');reply.header('Cache-Control','no-store');try{return (await pool.query('SELECT public.withdrawal_approval_history($1,$2) result',[a.id,req.params.id])).rows[0].result}catch(e){fail(e)}});
}
