import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,customer,ApiError,type Verify} from './auth.js';
const security=[{bearerAuth:[]}];
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
export function registerEquity(app:FastifyInstance,pool:Pool,verify:Verify){
 app.get('/api/v1/me/equity',{schema:{security}},async(req,reply)=>{
  const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
  const allowed=(await pool.query('SELECT public.investor_equity_eligible($1) result',[a.id])).rows[0].result;
  if(allowed!==true)throw new ApiError(403,'equity_forbidden');
  return {eligible:true,capitalStatementAvailable:false,financialExecutionEnabled:false};
 });
 app.get<{Querystring:{before?:string}}>('/api/v1/me/equity/treasury',{schema:{security,querystring:{type:'object',additionalProperties:false,properties:{before:uuid}}}},async(req,reply)=>{
  const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
  try{return (await pool.query('SELECT public.investor_equity_statement($1,$2) result',[a.id,req.query.before??null])).rows[0].result}
  catch(e){if((e as {code?:string}).code==='42501')throw new ApiError(403,'equity_forbidden');throw e}
 });
}
