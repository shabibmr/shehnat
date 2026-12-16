import {createHash} from 'node:crypto';
import type {FastifyInstance,FastifyRequest} from 'fastify';
import type {Pool,PoolClient} from 'pg';
import {actor,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
import {validDatabaseText,validDatabaseTimestamp} from './common-service-projection.js';

// Candidate contract for B01 review. This registrar is intentionally not mounted
// in app.ts until the restricted transactional adapter and API schema are agreed.
// The adapter MUST use the supplied client, enforce active actor and operation
// authorization in SQL, lock the family/revision, check independent approval,
// preserve actor/operation/key replay, and commit no transaction itself.
export type LegalAdminOperation='create'|'edit'|'submit'|'approve'|'reject'|'publish'|'retire';
type Status='draft'|'in_review'|'approved'|'rejected'|'published'|'retired';
type Command={operation:LegalAdminOperation;documentId?:string;revision?:number;expectedHash?:string;code?:string;locale?:string;title?:string;body?:string;contentHash?:string};
type Page={limit:number;before:string|null};
export interface LegalAdminPort {
 command(c:PoolClient,actorId:string,command:Command,key:string,requestId:string):Promise<unknown>;
 list(c:PoolClient,actorId:string,page:Page):Promise<unknown>;
 detail(c:PoolClient,actorId:string,documentId:string):Promise<unknown>;
 history(c:PoolClient,actorId:string,documentId:string,page:Page):Promise<unknown>;
}
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const hash=/^[0-9a-f]{64}$/;
const code=/^[A-Za-z0-9_.-]{1,80}$/;
const locale=/^[A-Za-z0-9-]{1,35}$/;
const states:Status[]=['draft','in_review','approved','rejected','published','retired'];
const expectedStatus:Record<LegalAdminOperation,Status>={create:'draft',edit:'draft',submit:'in_review',approve:'approved',reject:'rejected',publish:'published',retire:'retired'};
const invalid=():never=>{throw new ApiError(400,'invalid_request')};
const unavailable=():never=>{throw new ApiError(503,'legal_admin_unavailable')};
const obj=(v:unknown):v is Record<string,unknown>=>v!==null&&typeof v==='object'&&!Array.isArray(v);
const isUuid=(v:unknown):v is string=>typeof v==='string'&&uuid.test(v);
const isHash=(v:unknown):v is string=>typeof v==='string'&&hash.test(v);
const isRevision=(v:unknown):v is number=>typeof v==='number'&&Number.isSafeInteger(v)&&v>=1&&v<=2147483647;
const matches=(v:unknown,re:RegExp):v is string=>typeof v==='string'&&re.test(v);
const bounded=(v:unknown,max:number):v is string=>validDatabaseText(v)&&v.trim().length>0&&Buffer.byteLength(v,'utf8')<=max;
const sha=(body:string)=>createHash('sha256').update(body,'utf8').digest('hex');
function exact(v:Record<string,unknown>,keys:string[]){return Object.keys(v).length===keys.length&&keys.every(k=>Object.hasOwn(v,k))}
function documentId(value:unknown){if(typeof value!=='string'||!uuid.test(value.toLowerCase()))return invalid();return value.toLowerCase()}
function commandInput(operation:LegalAdminOperation,id:unknown,value:unknown):Command{
 if(!obj(value))return invalid();
 if(operation==='create'){
  if(!exact(value,['code','locale','title','body'])||!matches(value.code,code)||!matches(value.locale,locale)||!bounded(value.title,512)||!bounded(value.body,524288))return invalid();
  return {operation,code:value.code,locale:value.locale,title:value.title,body:value.body,contentHash:sha(value.body)};
 }
 const docId=documentId(id);
 const keys=operation==='edit'?['revision','contentHash','title','body']:['revision','contentHash'];
 if(!exact(value,keys)||!isRevision(value.revision)||!isHash(value.contentHash))return invalid();
 const base={operation,documentId:docId,revision:value.revision,expectedHash:value.contentHash};
 if(operation==='edit'){
  if(!bounded(value.title,512)||!bounded(value.body,524288))return invalid();
  return {...base,title:value.title,body:value.body,contentHash:sha(value.body)};
 }
 return base;
}
function projectDocument(value:unknown,withBody:boolean){
 if(!obj(value))return unavailable();
 const {id,code:docCode,locale:docLocale,revision,title,contentHash,status,authorId,reviewerId,publisherId,effectiveFrom}=value;
 if(!isUuid(id)||!matches(docCode,code)||!matches(docLocale,locale)||!isRevision(revision)||!bounded(title,512)||!isHash(contentHash)||typeof status!=='string'||!states.includes(status as Status)||!isUuid(authorId))return unavailable();
 if(reviewerId!==null&&(!isUuid(reviewerId)||reviewerId===authorId))return unavailable();
 if(publisherId!==null&&(!isUuid(publisherId)||publisherId===authorId||publisherId===reviewerId))return unavailable();
 if((status==='draft'||status==='in_review')&&(reviewerId!==null||publisherId!==null))return unavailable();
 if((status==='approved'||status==='rejected')&&(!isUuid(reviewerId)||publisherId!==null))return unavailable();
 if((status==='published'||status==='retired')&&(!isUuid(reviewerId)||!isUuid(publisherId)||!validDatabaseTimestamp(effectiveFrom)))return unavailable();
 if(status!=='published'&&status!=='retired'&&effectiveFrom!==null)return unavailable();
 const result={id,code:docCode,locale:docLocale,revision,title,contentHash,status,authorId,reviewerId,publisherId,effectiveFrom};
 if(!withBody)return result;
 if(!bounded(value.body,524288)||sha(value.body)!==contentHash)return unavailable();
 return {...result,body:value.body};
}
function receipt(value:unknown,c:Command,actorId:string){
 if(!obj(value)||value.operation!==c.operation||value.actorId!==actorId)return unavailable();
 const d=projectDocument(value,false);
 if(d.status!==expectedStatus[c.operation]||(c.documentId!==undefined&&d.id!==c.documentId)||(c.revision!==undefined&&d.revision!==c.revision)||d.contentHash!==(c.contentHash??c.expectedHash))return unavailable();
 if(c.operation==='create'&&(d.code!==c.code||d.locale!==c.locale))return unavailable();
 if((c.operation==='create'||c.operation==='edit'||c.operation==='submit')&&d.authorId!==actorId)return unavailable();
 if((c.operation==='approve'||c.operation==='reject')&&d.reviewerId!==actorId)return unavailable();
 if(c.operation==='publish'&&d.publisherId!==actorId)return unavailable();
 if(c.title!==undefined&&d.title!==c.title)return unavailable();
 return {...d,operation:c.operation};
}
function pageInput(value:unknown):Page{
 if(!obj(value)||Object.keys(value).some(k=>k!=='before'&&k!=='limit'))return invalid();
 const limit=value.limit===undefined?50:typeof value.limit==='string'&&/^(?:[1-9]|[1-4][0-9]|50)$/.test(value.limit)?Number(value.limit):0;
 if(!limit)return invalid();
 return {limit,before:value.before===undefined?null:documentId(value.before)};
}
function projectPage<T extends {id:string}>(value:unknown,page:Page,project:(row:unknown)=>T){
 if(!obj(value)||!Array.isArray(value.items)||value.items.length>page.limit)return unavailable();
 let previous=page.before;
 const items=value.items.map(raw=>{const item=project(raw);if(previous!==null&&item.id>=previous)return unavailable();previous=item.id;return item});
 const next=value.nextBefore;
 if(next!==null&&(!isUuid(next)||items.length!==page.limit||next!==previous))return unavailable();
 return {items,nextBefore:next};
}
function projectHistory(value:unknown,id:string,page:Page){
 if(!obj(value)||value.documentId!==id)return unavailable();
 return {documentId:id,...projectPage(value,page,raw=>{
  if(!obj(raw)||raw.documentId!==id||!isUuid(raw.id)||!isUuid(raw.actorId)||!isRevision(raw.revision)||!isHash(raw.contentHash)||!validDatabaseTimestamp(raw.occurredAt)||!['create','edit','submit','approve','reject','publish','retire'].includes(String(raw.operation)))return unavailable();
  return {id:raw.id,documentId:id,actorId:raw.actorId,revision:raw.revision,contentHash:raw.contentHash,operation:String(raw.operation),occurredAt:raw.occurredAt};
 })};
}
function mapError(error:unknown):never{
 const sql=(error as {code?:string})?.code;
 if(sql==='22023')return invalid();
 if(sql==='42501')throw new ApiError(403,'forbidden');
 if(sql==='P0002')throw new ApiError(404,'not_found');
 if(sql==='40001')throw new ApiError(409,'legal_revision_or_key_conflict');
 if(sql==='55000')return unavailable();
 throw error;
}
export function registerLegalAdministration(app:FastifyInstance,pool:Pool,verify:Verify,port:LegalAdminPort){
 const base='/api/v1/staff/legal/documents';
 const params={type:'object',additionalProperties:false,required:['id'],properties:{id:{type:'string',pattern:'^[0-9a-fA-F-]{36}$'}}};
 const query={type:'object',additionalProperties:false,properties:{before:{type:'string'},limit:{type:'string'}}};
 const security=[{bearerAuth:[]}];
 const scoped=async(req:FastifyRequest)=>{const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'staff_required');if(!isUuid(a.id))return unavailable();return a.id};
 app.get<{Querystring:unknown}>(base,{schema:{security,querystring:query}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await scoped(req),page=pageInput(req.query);
  try{return await tx(pool,async c=>projectPage(await port.list(c,a,page),page,row=>projectDocument(row,false)))}catch(e){mapError(e)}
 });
 app.get<{Params:{id:string}}>(base+'/:id',{schema:{security,params}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await scoped(req),id=documentId(req.params.id);
  try{return await tx(pool,async c=>{const d=projectDocument(await port.detail(c,a,id),true);if(d.id!==id)return unavailable();return d})}catch(e){mapError(e)}
 });
 app.get<{Params:{id:string};Querystring:unknown}>(base+'/:id/history',{schema:{security,params,querystring:query}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await scoped(req),id=documentId(req.params.id),page=pageInput(req.query);
  try{return await tx(pool,async c=>projectHistory(await port.history(c,a,id,page),id,page))}catch(e){mapError(e)}
 });
 const writes:{operation:LegalAdminOperation;method:'POST'|'PATCH';url:string}[]=[
  {operation:'create',method:'POST',url:base},{operation:'edit',method:'PATCH',url:base+'/:id'},
  ...(['submit','approve','reject','publish','retire'] as const).map(operation=>({operation,method:'POST' as const,url:base+'/:id/'+operation}))
 ];
 for(const route of writes)app.route<{Params:{id?:string};Body:unknown}>({
  method:route.method,url:route.url,bodyLimit:4194304,
  schema:{security,...(route.operation==='create'?{}:{params})},
  handler:async(req,reply)=>{
   reply.header('Cache-Control','no-store');const a=await scoped(req);
   const key=req.headers['idempotency-key'];
   if(typeof key!=='string'||!/^[A-Za-z0-9_.:-]{1,100}$/.test(key))throw new ApiError(400,'idempotency_key_required');
   const command=commandInput(route.operation,req.params?.id,req.body);
   try{return await tx(pool,async c=>receipt(await port.command(c,a,command,key,req.id),command,a))}catch(e){mapError(e)}
  }
 });
}
