import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'},hash={type:'string',pattern:'^[0-9a-f]{64}$'},time={type:'string',format:'date-time'};
const code={type:'string',pattern:'^[A-Za-z0-9_.-]{1,80}$'},locale={type:'string',pattern:'^[A-Za-z0-9-]{1,35}$'};
const obj=(properties:Record<string,unknown>)=>({type:'object',additionalProperties:false,properties,required:Object.keys(properties)});
function fail(e:unknown):never{const code=(e as {code?:string})?.code;if(code==='22023')throw new ApiError(400,'invalid_request');if(code==='42501')throw new ApiError(403,'forbidden');if(code==='P0002')throw new ApiError(404,'not_found');if(code==='40001')throw new ApiError(409,'legal_revision_or_key_conflict');if(code==='55000')throw new ApiError(503,'legal_content_unavailable');throw e}
export function registerLegalConsent(app:FastifyInstance,pool:Pool,verify:Verify){
 app.get<{Params:{code:string};Querystring:{locale:string}}>('/api/v1/legal/:code',{schema:{params:obj({code}),querystring:obj({locale}),response:{200:obj({id:uuid,code,locale,revision:{type:'integer',minimum:1},title:{type:'string'},body:{type:'string'},contentHash:hash,effectiveFrom:time})}}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');try{return (await pool.query('SELECT public.read_effective_legal_document($1,$2) result',[req.params.code,req.query.locale])).rows[0].result}catch(e){fail(e)}
 });
 app.get<{Querystring:{before?:string;limit?:string}}>('/api/v1/me/consents',{schema:{security:[{bearerAuth:[]}],querystring:{type:'object',additionalProperties:false,properties:{before:uuid,limit:{type:'string',pattern:'^([1-9]|[1-4][0-9]|50),{schema:{security:[{bearerAuth:[]}],params:obj({code}),querystring:obj({locale}),response:{200:obj({legalDocumentId:uuid,code,locale,revision:{type:'integer',minimum:1},contentHash:hash,accepted:{type:'boolean'},acceptedAt:{anyOf:[time,{type:'null'}]}})}}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);
  try{return (await pool.query('SELECT public.read_own_effective_consent($1,$2,$3) result',[a.id,req.params.code,req.query.locale])).rows[0].result}catch(e){fail(e)}
 });
 app.post<{Body:{legalDocumentId:string;contentHash:string}}>('/api/v1/me/consents',{schema:{security:[{bearerAuth:[]}],body:obj({legalDocumentId:uuid,contentHash:hash}),response:{200:obj({id:uuid,legalDocumentId:uuid,contentHash:hash,acceptedAt:time})}}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);const key=req.headers['idempotency-key'];
  if(typeof key!=='string'||!/^[A-Za-z0-9_.:-]{1,100}$/.test(key))throw new ApiError(400,'idempotency_key_required');
  const result=await tx(pool,async c=>{try{return (await c.query('SELECT public.accept_effective_legal_document($1,$2,$3,$4,$5) result',[a.id,req.body.legalDocumentId,req.body.contentHash,key,req.id])).rows[0].result}catch(e){fail(e)}});
  return reply.code(200).send(result);
 });
}
}}},response:{200:obj({items:{type:'array',items:obj({id:uuid,legalDocumentId:uuid,code,locale,revision:{type:'integer',minimum:1},contentHash:hash,acceptedAt:time})},nextBefore:{anyOf:[uuid,{type:'null'}]}})}}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);
  try{return (await pool.query('SELECT public.list_own_legal_consents($1,$2::uuid,$3) result',[a.id,req.query.before??null,Number(req.query.limit??50)])).rows[0].result}catch(e){fail(e)}
 });
 app.get<{Params:{code:string};Querystring:{locale:string}}>('/api/v1/me/consents/:code',{schema:{security:[{bearerAuth:[]}],params:obj({code}),querystring:obj({locale}),response:{200:obj({legalDocumentId:uuid,code,locale,revision:{type:'integer',minimum:1},contentHash:hash,accepted:{type:'boolean'},acceptedAt:{anyOf:[time,{type:'null'}]}})}}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);
  try{return (await pool.query('SELECT public.read_own_effective_consent($1,$2,$3) result',[a.id,req.params.code,req.query.locale])).rows[0].result}catch(e){fail(e)}
 });
 app.post<{Body:{legalDocumentId:string;contentHash:string}}>('/api/v1/me/consents',{schema:{security:[{bearerAuth:[]}],body:obj({legalDocumentId:uuid,contentHash:hash}),response:{200:obj({id:uuid,legalDocumentId:uuid,contentHash:hash,acceptedAt:time})}}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);const key=req.headers['idempotency-key'];
  if(typeof key!=='string'||!/^[A-Za-z0-9_.:-]{1,100}$/.test(key))throw new ApiError(400,'idempotency_key_required');
  const result=await tx(pool,async c=>{try{return (await c.query('SELECT public.accept_effective_legal_document($1,$2,$3,$4,$5) result',[a.id,req.body.legalDocumentId,req.body.contentHash,key,req.id])).rows[0].result}catch(e){fail(e)}});
  return reply.code(200).send(result);
 });
}
