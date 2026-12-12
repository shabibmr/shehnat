import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,customer,ApiError,type Verify} from './auth.js';

const security=[{bearerAuth:[]}];
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
function fail(error:unknown):never{
 const code=(error as {code?:string}).code;
 if(code==='42501')throw new ApiError(403,'forbidden');
 if(code==='P0002')throw new ApiError(404,'not_found');
 if(code==='22023')throw new ApiError(400,'invalid_request');
 throw error;
}
export function registerNotifications(app:FastifyInstance,pool:Pool,verify:Verify){
 app.get<{Querystring:{before?:string;unread?:string}}>('/api/v1/me/notifications',{
  schema:{security,querystring:{type:'object',additionalProperties:false,properties:{before:uuid,unread:{type:'string',enum:['true','false']}}}}
 },async(req,reply)=>{
  const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
  try{return (await pool.query('SELECT public.investor_inbox($1,$2,$3) result',[a.id,req.query.before??null,req.query.unread==='true'])).rows[0].result}catch(e){fail(e)}
 });
 app.post<{Params:{id:string}}>('/api/v1/me/notifications/:id/read',{
  schema:{security,params:{type:'object',additionalProperties:false,required:['id'],properties:{id:uuid}}}
 },async(req,reply)=>{
  const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
  try{return (await pool.query('SELECT public.investor_notification_read($1,$2) result',[a.id,req.params.id])).rows[0].result}catch(e){fail(e)}
 });
}
