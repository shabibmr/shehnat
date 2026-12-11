import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,ApiError,type Verify} from './auth.js';
import {validateActivityRange} from './listing-activity-report.js';
import {treasuryExportCsv} from './operational-activity-reports.js';
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const date={type:'string',pattern:'^[0-9]{4}-[0-9]{2}-[0-9]{2}$'},time={type:'string',format:'date-time'};
const status={type:'string',enum:['proposed','approved','rejected','executed','cancelled']};
const nullable=(x:Record<string,unknown>)=>({anyOf:[x,{type:'null'}]});
const obj=(properties:Record<string,unknown>)=>({type:'object',additionalProperties:false,required:Object.keys(properties),properties});
const metadata=obj({id:uuid,state:{type:'string',enum:['queued','ready','failed','cancelled']},from:date,until:date,statusFilter:nullable(status),createdAt:time,completedAt:nullable(time),errorCode:nullable({type:'string',enum:['access_revoked','window_too_large']})});
const security=[{bearerAuth:[]}];
async function command(pool:Pool,sql:string,args:unknown[]){
 try{return (await pool.query(sql,args)).rows[0].result}
 catch(e){const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'forbidden');if(code==='P0002')throw new ApiError(404,'not_found');if(code==='40001')throw new ApiError(409,'export_conflict');if(code==='54000')throw new ApiError(409,'export_capacity_reached');if(code==='22023'||code==='22008')throw new ApiError(400,'invalid_request');throw e}
}
type Create={requestKey:string;from:string;until:string;status?:string};
export function registerTreasuryExportJobs(app:FastifyInstance,pool:Pool,verify:Verify){
 const path='/api/v1/staff/reports/treasury-export-jobs';
 app.get<{Querystring:{before?:string;limit?:string;state?:string}}>(path,{schema:{security,querystring:{type:'object',additionalProperties:false,properties:{before:uuid,limit:{type:'string',pattern:'^([1-9]|[1-4][0-9]|50){schema:{security,body:{type:'object',additionalProperties:false,required:['requestKey','from','until'],properties:{requestKey:uuid,from:date,until:date,status}},response:{202:metadata}}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'forbidden');
  const b=req.body;validateActivityRange(b.from,b.until);const r=await command(pool,'SELECT public.enqueue_treasury_export($1,$2,$3::date,$4::date,$5) result',[a.id,b.requestKey,b.from,b.until,b.status??null]);return reply.code(202).send(r);
 });
 app.get<{Params:{id:string}}>(path+'/:id',{schema:{security,params:obj({id:uuid}),response:{200:metadata}}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'forbidden');
  return command(pool,'SELECT public.read_treasury_export_job($1,$2,false) result',[a.id,req.params.id]);
 });
 app.post<{Params:{id:string}}>(path+'/:id/cancel',{schema:{security,params:obj({id:uuid}),response:{200:metadata}}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'forbidden');
  return command(pool,'SELECT public.cancel_treasury_export_job($1,$2) result',[a.id,req.params.id]);
 });
 app.get<{Params:{id:string}}>(path+'/:id/download',{schema:{security,params:obj({id:uuid}),response:{200:{type:'string'}}}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'forbidden');
  const r=await command(pool,'SELECT public.read_treasury_export_job($1,$2,true) result',[a.id,req.params.id]);
  const bytes=treasuryExportCsv(r.items);reply.header('Content-Disposition','attachment; filename="treasury-activity.csv"').type('text/csv; charset=utf-8');return reply.send(bytes);
 });
}
},state:{type:'string',enum:['queued','ready','failed','cancelled']}}},response:{200:obj({items:{type:'array',items:metadata},nextBefore:nullable(uuid)})}}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'forbidden');
  const q=req.query;return command(pool,'SELECT public.list_treasury_export_jobs($1,$2::uuid,$3,$4) result',[a.id,q.before??null,Number(q.limit??50),q.state??null]);
 });
 app.post<{Body:Create}>(path,{schema:{security,body:{type:'object',additionalProperties:false,required:['requestKey','from','until'],properties:{requestKey:uuid,from:date,until:date,status}},response:{202:metadata}}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'forbidden');
  const b=req.body;validateActivityRange(b.from,b.until);const r=await command(pool,'SELECT public.enqueue_treasury_export($1,$2,$3::date,$4::date,$5) result',[a.id,b.requestKey,b.from,b.until,b.status??null]);return reply.code(202).send(r);
 });
 app.get<{Params:{id:string}}>(path+'/:id',{schema:{security,params:obj({id:uuid}),response:{200:metadata}}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'forbidden');
  return command(pool,'SELECT public.read_treasury_export_job($1,$2,false) result',[a.id,req.params.id]);
 });
 app.post<{Params:{id:string}}>(path+'/:id/cancel',{schema:{security,params:obj({id:uuid}),response:{200:metadata}}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'forbidden');
  return command(pool,'SELECT public.cancel_treasury_export_job($1,$2) result',[a.id,req.params.id]);
 });
 app.get<{Params:{id:string}}>(path+'/:id/download',{schema:{security,params:obj({id:uuid}),response:{200:{type:'string'}}}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'forbidden');
  const r=await command(pool,'SELECT public.read_treasury_export_job($1,$2,true) result',[a.id,req.params.id]);
  const bytes=treasuryExportCsv(r.items);reply.header('Content-Disposition','attachment; filename="treasury-activity.csv"').type('text/csv; charset=utf-8');return reply.send(bytes);
 });
}
