import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,customer,ApiError,type Verify} from './auth.js';
import {apiErrorResponse} from './admin-read-contracts.js';
const security=[{bearerAuth:[]}];
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const obj=(properties:Record<string,unknown>)=>({type:'object',properties,required:Object.keys(properties),additionalProperties:false});
const flags={capitalStatementAvailable:{type:'boolean',enum:[false]},financialExecutionEnabled:{type:'boolean',enum:[false]}};
const errors=Object.fromEntries([400,401,403,429,500].map(code=>[code,apiErrorResponse]));
const eligibilityResponse={200:obj({eligible:{type:'boolean',enum:[true]},...flags}),...errors};
const distribution=obj({id:uuid,amount_cents:{type:'string',pattern:'^[1-9][0-9]*$'},posted_at:{type:'string',format:'date-time'},ledger_transaction_id:uuid});
const statementResponse={200:obj({items:{type:'array',items:distribution,maxItems:50},nextCursor:{...uuid,nullable:true},currency:{type:'string',enum:['USD']},...flags}),...errors};
const capitalEntry=obj({id:uuid,entry_kind:{type:'string',enum:['opening_balance','contribution','withdrawal','adjustment']},amount_cents:{type:'string',pattern:'^-?[1-9][0-9]*$'},effective_date:{type:'string',format:'date'},recorded_at:{type:'string',format:'date-time'}});
// Owner-recorded history. Not a ledger posting and not a calculated entitlement.
const capitalResponse={200:obj({items:{type:'array',items:capitalEntry,maxItems:50},nextCursor:{...uuid,nullable:true},balanceCents:{type:'string',pattern:'^(?:0|[1-9][0-9]*)$'},currency:{type:'string',enum:['USD']},source:{type:'string',enum:['admin_recorded']},ledgerPosted:{type:'boolean',enum:[false]}}),...errors};
export function registerEquity(app:FastifyInstance,pool:Pool,verify:Verify){
 app.get('/api/v1/me/equity',{schema:{security,response:eligibilityResponse}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);customer(a);
  const allowed=(await pool.query('SELECT public.investor_equity_eligible($1) result',[a.id])).rows[0].result;
  if(allowed!==true)throw new ApiError(403,'equity_forbidden');
  return {eligible:true,capitalStatementAvailable:false,financialExecutionEnabled:false};
 });
 app.get<{Querystring:{before?:string}}>('/api/v1/me/equity/treasury',{schema:{security,response:statementResponse,querystring:{type:'object',additionalProperties:false,properties:{before:uuid}}}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);customer(a);
  try{return (await pool.query('SELECT public.investor_equity_statement($1,$2) result',[a.id,req.query.before??null])).rows[0].result}
  catch(e){if((e as {code?:string}).code==='42501')throw new ApiError(403,'equity_forbidden');throw e}
 });
 app.get<{Querystring:{before?:string}}>('/api/v1/me/equity/capital',{schema:{security,response:capitalResponse,querystring:{type:'object',additionalProperties:false,properties:{before:uuid}}}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);customer(a);
  try{return (await pool.query('SELECT public.investor_equity_capital($1,$2) result',[a.id,req.query.before??null])).rows[0].result}
  catch(e){if((e as {code?:string}).code==='42501')throw new ApiError(403,'equity_forbidden');throw e}
 });
}
