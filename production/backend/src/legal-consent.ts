import {createHash} from 'node:crypto';
import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
import {validDatabaseText,validDatabaseTimestamp as validTime} from './common-service-projection.js';
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'},hash={type:'string',pattern:'^[0-9a-f]{64}$'},time={type:'string',format:'date-time'};
const code={type:'string',pattern:'^[A-Za-z0-9_.-]{1,80}$'},locale={type:'string',pattern:'^[A-Za-z0-9-]{1,35}$'};
const obj=(properties:Record<string,unknown>)=>({type:'object',additionalProperties:false,properties,required:Object.keys(properties)});
function fail(e:unknown):never{const code=(e as {code?:string})?.code;if(code==='22023')throw new ApiError(400,'invalid_request');if(code==='42501')throw new ApiError(403,'forbidden');if(code==='P0002')throw new ApiError(404,'not_found');if(code==='40001')throw new ApiError(409,'legal_revision_or_key_conflict');if(code==='55000')throw new ApiError(503,'legal_content_unavailable');throw e}

const validUuid=(v:unknown):v is string=>typeof v==='string'&&new RegExp(uuid.pattern).test(v)&&v===v.toLowerCase();
const validHash=(v:unknown):v is string=>typeof v==='string'&&new RegExp(hash.pattern).test(v);
const unavailable=():never=>{throw new ApiError(503,'legal_content_unavailable')};
function record(value:unknown):Record<string,unknown>{
 if(!value||typeof value!=='object'||Array.isArray(value))return unavailable();
 return value as Record<string,unknown>;
}
function legalIdentity(v:Record<string,unknown>,expectedCode?:string,expectedLocale?:string){
 if(typeof v.code!=='string'||!new RegExp(code.pattern).test(v.code)||(expectedCode!==undefined&&v.code!==expectedCode)||typeof v.locale!=='string'||!new RegExp(locale.pattern).test(v.locale)||(expectedLocale!==undefined&&v.locale!==expectedLocale)||typeof v.revision!=='number'||!Number.isSafeInteger(v.revision)||v.revision<1||v.revision>2147483647||!validHash(v.contentHash))return unavailable();
 return {code:v.code,locale:v.locale,revision:v.revision,contentHash:v.contentHash};
}
/** Validate the exact published document and body digest before returning the existing public contract. */
export function validateEffectiveLegalDocument(value:unknown,expectedCode:string,expectedLocale:string){
 const v=record(value);const identity=legalIdentity(v,expectedCode,expectedLocale);
 if(!validUuid(v.id)||!validDatabaseText(v.title)||!v.title.trim()||!validDatabaseText(v.body)||!v.body.trim()||Buffer.byteLength(v.body,'utf8')>524288||createHash('sha256').update(v.body,'utf8').digest('hex')!==identity.contentHash||!validTime(v.effectiveFrom))return unavailable();
 return {id:v.id,...identity,title:v.title,body:v.body,effectiveFrom:v.effectiveFrom};
}

/** Bind a historical body to trusted, actor-scoped immutable acceptance metadata.
 * This is projection validation only; callers must establish authorization in SQL.
 * It must never be used as evidence of current consent eligibility.
 */
export function validateHistoricalLegalDocument(value:unknown,acceptance:unknown){
 const receipt=record(acceptance);
 const identity=legalIdentity(receipt);
 if(!validUuid(receipt.id)||!validUuid(receipt.legalDocumentId)||!validTime(receipt.acceptedAt))return unavailable();
 const document=validateEffectiveLegalDocument(value,identity.code,identity.locale);
 if(document.id!==receipt.legalDocumentId||document.revision!==identity.revision||document.contentHash!==identity.contentHash)return unavailable();
 return document;
}

/** Reject inconsistent current consent projections rather than serializing false acceptance. */
export function validateEffectiveConsent(value:unknown,expectedCode:string,expectedLocale:string){
 const v=record(value);const identity=legalIdentity(v,expectedCode,expectedLocale);
 if(!validUuid(v.legalDocumentId)||typeof v.accepted!=='boolean')return unavailable();
 const acceptedAt=v.accepted?(validTime(v.acceptedAt)?v.acceptedAt:unavailable()):(v.acceptedAt===null?null:unavailable());
 return {legalDocumentId:v.legalDocumentId,...identity,accepted:v.accepted,acceptedAt};
}
/** Compare trusted current consent evidence with the exact reviewed disclosure.
 * No applicability rule or financial authorization is established here.
 * The caller must obtain both projections under its authorized transaction locks.
 */
export function validateReviewedDisclosure(reviewed:unknown,current:unknown){
 const review=record(reviewed);
 const identity=legalIdentity(review);
 if(!validUuid(review.legalDocumentId))return unavailable();
 const consent=validateEffectiveConsent(current,identity.code,identity.locale);
 if(!consent.accepted||consent.acceptedAt===null||consent.legalDocumentId!==review.legalDocumentId||consent.revision!==identity.revision||consent.contentHash!==identity.contentHash)return unavailable();
 return {legalDocumentId:consent.legalDocumentId,...identity,acceptedAt:consent.acceptedAt};
}
/** Preserve bounded, strictly descending history and allowlist the established fields. */
export function validateConsentHistory(value:unknown,limit:number,before?:string){
 if(!Number.isInteger(limit)||limit<1||limit>50||(before!==undefined&&!new RegExp(uuid.pattern).test(before)))return unavailable();
 const v=record(value);
 if(!Array.isArray(v.items)||v.items.length>limit)return unavailable();
 let previous=before?.toLowerCase();
 const items=v.items.map(raw=>{
  const row=record(raw);const identity=legalIdentity(row);
  if(!validUuid(row.id)||(previous!==undefined&&row.id>=previous)||!validUuid(row.legalDocumentId)||!validTime(row.acceptedAt))return unavailable();
  previous=row.id;
  return {id:row.id,legalDocumentId:row.legalDocumentId,...identity,acceptedAt:row.acceptedAt};
 });
 const next=v.nextBefore;
 if(next!==null&&(!validUuid(next)||items.length!==limit||next!==items.at(-1)?.id))return unavailable();
 return {items,nextBefore:next};
}
function singleResult(rows:{result:unknown}[]):unknown{
 if(rows.length!==1)return unavailable();
 return rows[0].result;
}

/** Fail closed on a malformed or misbound DB command result before committing. */
export function validateConsentReceipt(value:unknown,documentId:string,contentHash:string){
 if(!value||typeof value!=='object'||Array.isArray(value)||!('id' in value)||!validUuid(value.id)||!('legalDocumentId' in value)||!validUuid(value.legalDocumentId)||value.legalDocumentId!==documentId.toLowerCase()||!('contentHash' in value)||!validHash(value.contentHash)||value.contentHash!==contentHash||!('acceptedAt' in value)||!validTime(value.acceptedAt))throw new ApiError(503,'legal_content_unavailable');
 return {id:value.id,legalDocumentId:value.legalDocumentId,contentHash:value.contentHash,acceptedAt:value.acceptedAt};
}
export function registerLegalConsent(app:FastifyInstance,pool:Pool,verify:Verify){
 app.get<{Params:{code:string};Querystring:{locale:string}}>('/api/v1/legal/:code',{schema:{params:obj({code}),querystring:obj({locale}),response:{200:obj({id:uuid,code,locale,revision:{type:'integer',minimum:1},title:{type:'string'},body:{type:'string'},contentHash:hash,effectiveFrom:time})}}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');try{return validateEffectiveLegalDocument(singleResult((await pool.query<{result:unknown}>('SELECT public.read_effective_legal_document($1,$2) result',[req.params.code,req.query.locale])).rows),req.params.code,req.query.locale)}catch(e){fail(e)}
 });
 app.get<{Querystring:{before?:string;limit?:string}}>('/api/v1/me/consents',{schema:{security:[{bearerAuth:[]}],querystring:{type:'object',additionalProperties:false,properties:{before:uuid,limit:{type:'string',pattern:'^([1-9]|[1-4][0-9]|50)$'}}},response:{200:obj({items:{type:'array',items:obj({id:uuid,legalDocumentId:uuid,code,locale,revision:{type:'integer',minimum:1},contentHash:hash,acceptedAt:time})},nextBefore:{anyOf:[uuid,{type:'null'}]}})}}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);
  try{const limit=Number(req.query.limit??50);return validateConsentHistory(singleResult((await pool.query<{result:unknown}>('SELECT public.list_own_legal_consents($1,$2::uuid,$3) result',[a.id,req.query.before??null,limit])).rows),limit,req.query.before)}catch(e){fail(e)}
 });
 app.get<{Params:{code:string};Querystring:{locale:string}}>('/api/v1/me/consents/:code',{schema:{security:[{bearerAuth:[]}],params:obj({code}),querystring:obj({locale}),response:{200:obj({legalDocumentId:uuid,code,locale,revision:{type:'integer',minimum:1},contentHash:hash,accepted:{type:'boolean'},acceptedAt:{anyOf:[time,{type:'null'}]}})}}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);
  try{return validateEffectiveConsent(singleResult((await pool.query<{result:unknown}>('SELECT public.read_own_effective_consent($1,$2,$3) result',[a.id,req.params.code,req.query.locale])).rows),req.params.code,req.query.locale)}catch(e){fail(e)}
 });
 app.post<{Body:{legalDocumentId:string;contentHash:string}}>('/api/v1/me/consents',{schema:{security:[{bearerAuth:[]}],body:obj({legalDocumentId:uuid,contentHash:hash}),response:{200:obj({id:uuid,legalDocumentId:uuid,contentHash:hash,acceptedAt:time})}}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);const key=req.headers['idempotency-key'];
  if(typeof key!=='string'||!/^[A-Za-z0-9_.:-]{1,100}$/.test(key))throw new ApiError(400,'idempotency_key_required');
  const result=await tx(pool,async c=>{try{const {rows}=await c.query<{result:unknown}>('SELECT public.accept_effective_legal_document($1,$2,$3,$4,$5) result',[a.id,req.body.legalDocumentId,req.body.contentHash,key,req.id]);if(rows.length!==1)throw new ApiError(503,'legal_content_unavailable');return validateConsentReceipt(rows[0].result,req.body.legalDocumentId,req.body.contentHash)}catch(e){fail(e)}});
  return reply.code(200).send(result);
 });
}
