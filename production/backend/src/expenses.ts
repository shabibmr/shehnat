import {adminRemainingResponses} from './admin-read-contracts.js';
import {adminTreasuryResponses} from './admin-read-contracts.js';
import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,staff,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
import {shipmentResponses} from './shipment-response-contracts.js';
import {registerExpenseEvidence} from './expense-evidence.js';
import type {EvidenceStore} from './kyc-evidence.js';
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'},security=[{bearerAuth:[]}],params={type:'object',required:['id'],properties:{id:uuid}};
const str=(maxLength:number)=>({type:'string',minLength:1,maxLength});
function fail(e:unknown):never{const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'forbidden');if(code==='P0002')throw new ApiError(404,'not_found');if(code==='55000')throw new ApiError(503,'financial_execution_disabled');if(code==='22023')throw new ApiError(400,'invalid_request');if(code==='23514')throw new ApiError(422,'expense_funding_validation_failed');if(['P0001','40001','23505','40P01','55P03'].includes(code??''))throw new ApiError(409,'expense_rejected');throw e}
export function registerExpenses(app:FastifyInstance,pool:Pool,verify:Verify,store?:EvidenceStore){
 registerExpenseEvidence(app,pool,verify,store);
 app.get<{Params:{id:string};Querystring:{after?:string;limit?:string}}>('/api/v1/shipments/:id/expenses',{schema:{security,response:adminRemainingResponses.expenses,params,querystring:{type:'object',additionalProperties:false,properties:{after:uuid,limit:{type:'string',pattern:'^([1-9]|[1-9][0-9]|100)$'}}}}},async(req,reply)=>{
  const a=await actor(req,pool,verify),q=req.query;reply.header('Cache-Control','no-store');
  try{
   if(q.after!==undefined||q.limit!==undefined)return (await pool.query('SELECT public.ops_expense_page($1,$2,$3,$4) result',[a.id,req.params.id,q.after??null,Number(q.limit??100)])).rows[0].result;
   return (await pool.query('SELECT public.expense_read($1,$2) result',[a.id,req.params.id])).rows[0].result;
  }catch(e){fail(e)}
 });
 app.post<{Params:{id:string};Body:{stepId?:string;categoryId:string;kind:string;description:string;amountCents:string;documentVersionId:string}}>('/api/v1/shipments/:id/expenses',{schema:{security,params,response:shipmentResponses.expenseProposal,body:{type:'object',additionalProperties:false,required:['categoryId','kind','description','amountCents','documentVersionId'],properties:{stepId:uuid,categoryId:uuid,kind:{type:'string',enum:['goods','step','unplanned']},description:str(1000),amountCents:{type:'string',pattern:'^[1-9][0-9]{0,9}$'},documentVersionId:uuid}}}},async(req,reply)=>{const a=await actor(req,pool,verify);const b=req.body,k=req.headers['idempotency-key'];if(typeof k!=='string'||!/^[A-Za-z0-9_.:-]{1,100}$/.test(k))throw new ApiError(400,'idempotency_key_required');const result=await tx(pool,async c=>{try{return (await c.query('SELECT public.expense_propose($1,$2,$3,$4,$5,$6,$7,$8,$9) result',[a.id,req.params.id,b.stepId??null,b.categoryId,b.kind,b.description,b.amountCents,b.documentVersionId,k])).rows[0].result}catch(e){fail(e)}});return reply.code(result.replayed?200:201).send(result)});
 app.post<{Params:{id:string};Body:{version:number;action:string;reason:string;paymentReference?:string}}>('/api/v1/staff/expenses/:id/decision',{schema:{security,response:adminTreasuryResponses.expenseDecision,params,body:{type:'object',additionalProperties:false,required:['version','action','reason'],properties:{version:{type:'integer',minimum:1},action:{type:'string',enum:['approve','reject','pay']},reason:str(1000),paymentReference:str(200)}}}},async req=>{const a=await actor(req,pool,verify);staff(a,'treasury.manage');const b=req.body;return tx(pool,async c=>{try{return (await c.query('SELECT public.expense_decide($1,$2,$3,$4,$5,$6) result',[a.id,req.params.id,b.version,b.action,b.reason,b.paymentReference??null])).rows[0].result}catch(e){fail(e)}})});
}
