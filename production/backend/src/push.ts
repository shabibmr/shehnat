import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,customer,ApiError,type Verify} from './auth.js';

const security=[{bearerAuth:[]}];
const token={type:'string',minLength:20,maxLength:4096};
const groups=['identity','investments','shipments','money'] as const;
type Groups=Record<(typeof groups)[number],boolean>;

function fail(error:unknown):never{
 const code=(error as {code?:string}|null)?.code;
 if(code==='42501')throw new ApiError(403,'forbidden');
 if(code==='22023'||code==='23514')throw new ApiError(400,'invalid_request');
 throw error;
}

/** Device registration and per-group choices for FCM push. SQL checks ownership. */
export function registerPush(app:FastifyInstance,pool:Pool,verify:Verify){
 const call=async(sql:string,values:unknown[])=>{
  try{const {rows}=await pool.query(sql,values);return rows[0]?.result}catch(error){fail(error)}
 };
 app.put<{Body:{token:string;platform:string}}>('/api/v1/me/push-devices',{
  schema:{security,body:{type:'object',additionalProperties:false,required:['token','platform'],properties:{token,platform:{type:'string',enum:['android','ios','web']}}}}
 },async(req,reply)=>{
  const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
  return call('SELECT public.investor_push_register($1,$2,$3) result',[a.id,req.body.token,req.body.platform]);
 });
 app.post<{Body:{token:string}}>('/api/v1/me/push-devices/remove',{
  schema:{security,body:{type:'object',additionalProperties:false,required:['token'],properties:{token}}}
 },async(req,reply)=>{
  const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
  return call('SELECT public.investor_push_remove($1,$2) result',[a.id,req.body.token]);
 });
 app.get('/api/v1/me/notification-preferences',{schema:{security}},async(req,reply)=>{
  const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
  return call('SELECT public.investor_push_preferences($1) result',[a.id]);
 });
 app.put<{Body:Groups}>('/api/v1/me/notification-preferences',{
  schema:{security,body:{type:'object',additionalProperties:false,required:[...groups],properties:Object.fromEntries(groups.map(g=>[g,{type:'boolean'}]))}}
 },async(req,reply)=>{
  const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
  return call('SELECT public.investor_push_set_preferences($1,$2,$3,$4,$5) result',[a.id,...groups.map(g=>req.body[g])]);
 });
}
