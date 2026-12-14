import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,staff,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const visibility={type:'string',enum:['internal','participant']};
const obj=(properties:Record<string,unknown>)=>({type:'object',additionalProperties:false,required:Object.keys(properties),properties});
const security=[{bearerAuth:[]}],date={type:'string',format:'date-time'};
const id=(v:unknown):v is string=>typeof v==='string'&&new RegExp(uuid.pattern).test(v)&&v===v.toLowerCase();
const dateValue=(v:unknown):v is string=>typeof v==='string'&&/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,6})?(?:Z|[+-]\d{2}:\d{2})$/.test(v)&&Number.isFinite(Date.parse(v));
function mapError(e:unknown):never{
 const code=(e as {code?:string}).code;
 if(code==='42501')throw new ApiError(403,'assigned_reviewer_required');
 if(code==='P0002')throw new ApiError(404,'not_found');
 if(code==='40001')throw new ApiError(409,'comment_conflict');
 if(code==='22023')throw new ApiError(400,'invalid_request');
 throw e;
}
export function validateStaffCommentPage(value:unknown,limit:number,before?:string){
 const fail=()=>{throw new ApiError(503,'comment_history_unavailable')};
 if(!Number.isInteger(limit)||limit<1||limit>50||before!==undefined&&!new RegExp(uuid.pattern).test(before))return fail();
 if(!value||typeof value!=='object'||!('items' in value)||!Array.isArray(value.items)||value.items.length>limit||!('nextBefore' in value))return fail();
 const items:{id:string;body:string;visibility:'internal'|'participant';authoredByMe:boolean;createdAt:string}[]=[];
 let previous=before?.toLowerCase();
 for(const row of value.items){
  if(!row||typeof row!=='object'||!id(row.id)||(previous!==undefined&&row.id>=previous)||!['internal','participant'].includes(row.visibility)||typeof row.body!=='string'||!row.body.trim()||[...row.body].length>4000||typeof row.authoredByMe!=='boolean'||!dateValue(row.createdAt))return fail();
  items.push({id:row.id,body:row.body,visibility:row.visibility,authoredByMe:row.authoredByMe,createdAt:row.createdAt});previous=row.id;
 }
 const next=value.nextBefore;
 if(next!==null&&(!id(next)||items.length!==limit||next!==items.at(-1)?.id))return fail();
 return {items,nextBefore:next};
}
export function registerStaffApplicationComments(app:FastifyInstance,pool:Pool,verify:Verify){
 const path='/api/v1/staff/approvals/:id/comments';
 app.get<{Params:{id:string};Querystring:{before?:string;limit?:string}}>(path,{schema:{security,params:obj({id:uuid}),querystring:{type:'object',additionalProperties:false,properties:{before:uuid,limit:{type:'string',pattern:'^([1-9]|[1-4][0-9]|50)$'}}},response:{200:obj({items:{type:'array',items:obj({id:uuid,body:{type:'string'},visibility,authoredByMe:{type:'boolean'},createdAt:date})},nextBefore:{anyOf:[uuid,{type:'null'}]}})}}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);staff(a,'application.review');const limit=Number(req.query.limit??50);
  try{return await tx(pool,async c=>{
   const {rows}=await c.query('SELECT public.list_staff_application_comments($1,$2,$3,$4,$5) result',[a.id,req.params.id,req.query.before??null,limit,req.id]);
   if(rows.length!==1)throw new ApiError(503,'comment_history_unavailable');
   return validateStaffCommentPage(rows[0].result,limit,req.query.before);
  })}catch(e){mapError(e)}
 });
 app.post<{Params:{id:string};Body:{version:number;body:string;visibility:'internal'|'participant'}}>(path,{schema:{security,params:obj({id:uuid}),body:obj({version:{type:'integer',minimum:1,maximum:2147483647},body:{type:'string',minLength:1,maxLength:4000},visibility}),response:{200:obj({id:uuid,applicationId:uuid,visibility,createdAt:date})}}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);staff(a,'application.review');
  const key=req.headers['idempotency-key'];if(typeof key!=='string'||!/^[A-Za-z0-9_.:-]{1,100}$/.test(key))throw new ApiError(400,'idempotency_key_required');
  if(!req.body.body.trim())throw new ApiError(400,'invalid_request');
  try{return await tx(pool,async c=>{
   const {rows}=await c.query('SELECT public.add_staff_application_comment($1,$2,$3,$4,$5,$6,$7) result',[a.id,req.params.id,req.body.version,req.body.visibility,req.body.body,key,req.id]);
   const v=rows[0]?.result;
   if(rows.length!==1||!v||typeof v!=='object'||!id(v.id)||!id(v.applicationId)||v.visibility!==req.body.visibility||!dateValue(v.createdAt))throw new ApiError(503,'comment_unavailable');
   return {id:v.id,applicationId:v.applicationId,visibility:v.visibility,createdAt:v.createdAt};
  })}catch(e){mapError(e)}
 });
}
