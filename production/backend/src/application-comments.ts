import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,customer,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const obj=(properties:Record<string,unknown>)=>({type:'object',additionalProperties:false,required:Object.keys(properties),properties});
const validId=(v:unknown):v is string=>typeof v==='string'&&new RegExp(uuid.pattern).test(v)&&v===v.toLowerCase();
const dateValue=(v:unknown):v is string=>typeof v==='string'&&/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,6})?(?:Z|[+-]\d{2}:\d{2})$/.test(v)&&Number.isFinite(Date.parse(v));
/** Validate the scoped DB projection before Fastify serialization, not after disclosure. */
export function validateApplicationCommentPage(value:unknown,limit:number,before?:string){
 const fail=()=>{throw new ApiError(503,'comment_history_unavailable')};
 if(!Number.isInteger(limit)||limit<1||limit>50||(before!==undefined&&!new RegExp(uuid.pattern).test(before)))return fail();
 if(!value||typeof value!=='object'||!('items' in value)||!Array.isArray(value.items)||value.items.length>limit||!('nextBefore' in value))return fail();
 const items:{id:string;body:string;visibility:'participant';authoredByMe:boolean;createdAt:string}[]=[];
 let previous=before?.toLowerCase();
 for(const raw of value.items){
  if(!raw||typeof raw!=='object'||!validId(raw.id)||(previous!==undefined&&raw.id>=previous)||raw.visibility!=='participant'||typeof raw.body!=='string'||raw.body.trim().length===0||[...raw.body].length>4000||typeof raw.authoredByMe!=='boolean'||!dateValue(raw.createdAt))return fail();
  items.push({id:raw.id,body:raw.body,visibility:'participant',authoredByMe:raw.authoredByMe,createdAt:raw.createdAt});previous=raw.id;
 }
 const next=value.nextBefore;
 if(next!==null&&(!validId(next)||items.length!==limit||next!==items.at(-1)?.id))return fail();
 return {items,nextBefore:next};
}
/** Validate the actor-scoped command result inside the write transaction. */
export function validateApplicationCommentReceipt(value:unknown,applicationId:string){
 if(!value||typeof value!=='object'||!('id' in value)||!validId(value.id)||!('applicationId' in value)||value.applicationId!==applicationId.toLowerCase()||!('visibility' in value)||value.visibility!=='participant'||!('createdAt' in value)||!dateValue(value.createdAt))throw new ApiError(503,'comment_unavailable');
 return {id:value.id,applicationId:value.applicationId,visibility:value.visibility,createdAt:value.createdAt};
}
export function registerApplicationComments(app:FastifyInstance,pool:Pool,verify:Verify){
 const listPath='/api/v1/applications/:id/comments';
 app.get<{Params:{id:string};Querystring:{before?:string;limit?:string}}>(listPath,{schema:{security:[{bearerAuth:[]}],params:obj({id:uuid}),querystring:{type:'object',additionalProperties:false,properties:{before:uuid,limit:{type:'string',pattern:'^([1-9]|[1-4][0-9]|50)$'}}},response:{200:obj({items:{type:'array',items:obj({id:uuid,body:{type:'string'},visibility:{type:'string',enum:['participant']},authoredByMe:{type:'boolean'},createdAt:{type:'string',format:'date-time'}})},nextBefore:{anyOf:[uuid,{type:'null'}]}})}}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);customer(a);
  try{
   const {rows}=await pool.query('SELECT public.list_own_application_comments($1,$2,$3,$4) result',[a.id,req.params.id,req.query.before??null,Number(req.query.limit??50)]);
   if(rows.length!==1)throw new ApiError(503,'comment_history_unavailable');
   return validateApplicationCommentPage(rows[0].result,Number(req.query.limit??50),req.query.before);
  }catch(e){const code=(e as {code?:string}).code;if(code==='P0002')throw new ApiError(404,'not_found');if(code==='22023')throw new ApiError(400,'invalid_request');throw e}
 });
 app.post<{Params:{id:string};Body:{body:string;visibility:'participant'}}>('/api/v1/applications/:id/comments',{schema:{security:[{bearerAuth:[]}],params:obj({id:uuid}),body:obj({body:{type:'string',minLength:1,maxLength:4000},visibility:{type:'string',enum:['participant']}}),response:{200:obj({id:uuid,applicationId:uuid,visibility:{type:'string',enum:['participant']},createdAt:{type:'string',format:'date-time'}})}}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);customer(a);
  const key=req.headers['idempotency-key'];if(typeof key!=='string'||!/^[A-Za-z0-9_.:-]{1,100}$/.test(key))throw new ApiError(400,'idempotency_key_required');
  if(!req.body.body.trim())throw new ApiError(400,'invalid_request');
  try{
   return await tx(pool,async c=>{
    const {rows}=await c.query<{result:unknown}>('SELECT public.add_own_application_comment($1,$2,$3,$4,$5) result',[a.id,req.params.id,req.body.body,key,req.id]);
    if(rows.length!==1)throw new ApiError(503,'comment_unavailable');
    return validateApplicationCommentReceipt(rows[0].result,req.params.id);
   });
  }catch(e){const code=(e as {code?:string}).code;if(code==='P0002')throw new ApiError(404,'not_found');if(code==='40001')throw new ApiError(409,'idempotency_conflict');if(code==='22023')throw new ApiError(400,'invalid_request');throw e}
 });
}
