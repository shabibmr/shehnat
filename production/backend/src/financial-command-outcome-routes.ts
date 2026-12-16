import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,ApiError,type Verify} from './auth.js';
import {apiErrorResponse} from './admin-read-contracts.js';
const security=[{bearerAuth:[]}],uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const response={200:{type:'object',additionalProperties:false,required:['commandId','executionAuthorized','outcome','state'],properties:{
 commandId:{type:'string',nullable:true},
 executionAuthorized:{type:'boolean',enum:[false]},
 outcome:{type:'object',nullable:true,additionalProperties:true,properties:{status:{type:'string'}},required:['status']},
 state:{type:'string',enum:['unresolved','prepared','recorded','abandoned']}}},
 ...Object.fromEntries([400,401,403,404,409,422,429,500,503].map(n=>[n,apiErrorResponse]))};
type Intent={family:'sales'|'overrun'|'settlement';key:string;kind:string;targetId:string;payload:Record<string,unknown>};
export function registerFinancialCommandOutcomes(app:FastifyInstance,pool:Pool,verify:Verify){
 // POST carries the original payload in the body, not URL/query logs. This is a read-only lookup.
 app.post<{Body:Intent}>('/api/v1/staff/financial-command-outcomes',{bodyLimit:32768,schema:{security,response,body:{
  type:'object',additionalProperties:false,required:['family','key','kind','targetId','payload'],properties:{
   family:{type:'string',enum:['sales','overrun','settlement']},key:{type:'string',pattern:'^[A-Za-z0-9_.:-]{1,100}$'},
   kind:{type:'string',minLength:1,maxLength:40},targetId:uuid,payload:{type:'object',maxProperties:6}
  }}}},async(req,reply)=>{
  const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'staff_required');
  const b=req.body,payload=JSON.stringify(b.payload);if(Buffer.byteLength(payload,'utf8')>16384)throw new ApiError(400,'invalid_request');
  reply.header('Cache-Control','no-store');
  try{
   const result=(await pool.query('SELECT public.staff_financial_command_outcome($1,$2,$3,$4,$5,$6::jsonb) result',[a.id,b.family,b.key,b.kind,b.targetId,payload])).rows[0]?.result;
   if(!result||result.executionAuthorized!==false)throw Error('invalid financial command outcome');
   return result;
  }catch(e){
   const code=(e as {code?:string}).code;
   if(code==='42501')throw new ApiError(403,'forbidden');
   if(['22023','22007','22008','22P02'].includes(code??''))throw new ApiError(400,'invalid_request');
   if(code==='40001')throw new ApiError(409,'command_conflict');
   if(code==='23514')throw new ApiError(422,'invalid_command_evidence');
   throw e;
  }
 });
}
