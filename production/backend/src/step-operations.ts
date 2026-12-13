import type {FastifyInstance,FastifyRequest} from 'fastify';
import type {Pool} from 'pg';
import {createHash} from 'node:crypto';
import {actor,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
import {decodeEvidence,evidenceStore,type EvidenceStore} from './kyc-evidence.js';
import {apiErrorResponse} from './admin-read-contracts.js';

const id={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const integer={type:'integer',minimum:0,maximum:2147483647};
const str=(maxLength:number)=>({type:'string',minLength:1,maxLength});
const obj=(properties:Record<string,unknown>,required=Object.keys(properties))=>({type:'object',additionalProperties:false,properties,required});
const arr=(items:Record<string,unknown>,maxItems=100)=>({type:'array',items,maxItems});
const errors=Object.fromEntries([400,401,403,404,409,413,422,429,500,503].map(s=>[s,apiErrorResponse]));
const nullableId={...id,nullable:true}, flag={type:'boolean'};
const mime={type:'string',enum:['application/pdf','image/jpeg','image/png']};
const scope={shipmentId:id,stepId:id,planRevision:integer,executionVersion:integer};
const receipt=obj({shipmentId:id,stepId:id,documentType:str(100),documentVersionId:id,scanStatus:{type:'string',enum:['clean']},replayed:flag});
const params=obj({id,stepId:id});
const revisions={planRevision:{type:'string',pattern:'^(0|[1-9][0-9]{0,9})$'},executionVersion:{type:'string',pattern:'^(0|[1-9][0-9]{0,9})$'}};
const query=obj({...revisions,after:id,limit:{type:'string',pattern:'^([1-9]|[1-9][0-9]|100)$'}},['planRevision','executionVersion']);
const security=[{bearerAuth:[]}];
const base='/api/v1/shipments/:id/steps/:stepId';
const historyFields={documentVersionId:id,stepId:id,documentType:str(100),planRevision:integer,executionVersion:integer,recordedAt:{type:'string',format:'date-time'},currentlyClean:flag,linked:flag};
const historicalReceipt=obj({shipmentId:id,requestKey:id,...historyFields});
const historicalPage=obj({shipmentId:id,items:arr(obj({...historyFields,filename:str(200)})),hasMore:flag});
const historicalQuery=obj({after:id,limit:{type:'string',pattern:'^([1-9]|[1-9][0-9]|100)$'}},[]);
type HistoricalLookup={requestKey:string;planRevision:number;executionVersion:number;documentType:string;filename:string;mimeType:string;sizeBytes:number;sha256:string};
type Params={id:string;stepId:string};
type Query={planRevision:string;executionVersion:string;after?:string;limit?:string};
type Upload={planRevision:number;executionVersion:number;documentType:string;requestKey:string;filename:string;mimeType:string;base64:string};
const uuid=new RegExp(id.pattern);
function fail(e:unknown):never{
 if(e instanceof ApiError)throw e;
 const code=(e as {code?:string})?.code;
 if(code==='42501')throw new ApiError(403,'forbidden');
 if(code==='P0002')throw new ApiError(404,'not_found');
 if(code==='55000')throw new ApiError(503,'shipment_execution_disabled');
 if(code==='22023'||code==='22P02')throw new ApiError(400,'invalid_request');
 if(code==='23514')throw new ApiError(422,'step_evidence_invalid');
 if(['40001','23505','40P01','55P03','P0001'].includes(code??''))throw new ApiError(409,'shipment_command_rejected');
 throw e;
}
function revision(v:string|number){const n=Number(v);if(!Number.isSafeInteger(n)||n<0||n>2147483647)throw new ApiError(400,'invalid_request');return n}
function sameId(v:unknown,expected:string){return typeof v==='string'&&uuid.test(v)&&v.toLowerCase()===expected.toLowerCase()}
export function validStepReceipt(value:unknown,p:Params,kind:string){
 if(!value||typeof value!=='object'||Array.isArray(value))throw new ApiError(503,'step_evidence_receipt_unavailable');
 const v=value as Record<string,unknown>;
 if(!sameId(v.shipmentId,p.id)||!sameId(v.stepId,p.stepId)||v.documentType!==kind||typeof v.documentVersionId!=='string'||!uuid.test(v.documentVersionId)||v.scanStatus!=='clean'||typeof v.replayed!=='boolean')throw new ApiError(503,'step_evidence_receipt_unavailable');
 return {shipmentId:v.shipmentId,stepId:v.stepId,documentType:v.documentType,documentVersionId:v.documentVersionId,scanStatus:'clean',replayed:v.replayed};
}
// Cleanup only a new, unreferenced encrypted object after a definite rollback
// or confirmed idempotent replay. An uncertain commit must retain its object.
async function discardNew(store:EvidenceStore,key:string,req:FastifyRequest){
 try{await store.remove(key)}catch{req.log.warn({code:'step_evidence_orphan_reconciliation_required',requestId:req.id})}
}
export function registerStepOperations(app:FastifyInstance,pool:Pool,verify:Verify,store:EvidenceStore|undefined=evidenceStore()){
 const staffActor=async(req:FastifyRequest)=>{const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'staff_required');return a};
 async function read(fn:'ops_step_assignees'|'ops_step_evidence',actorId:string,p:Params,plan:number,run:number,after:string|null,limit:number){
  try{return (await pool.query('SELECT public.'+fn+'($1,$2,$3,$4,$5,$6,$7) result',[actorId,p.id,p.stepId,plan,run,after,limit])).rows[0].result}catch(e){fail(e)}
 }
 app.post<{Params:Params;Body:HistoricalLookup}>(base+'/evidence/receipt',{bodyLimit:4096,config:{rateLimit:{max:20,timeWindow:'1 minute'}},schema:{security,params,body:obj({requestKey:id,planRevision:integer,executionVersion:integer,documentType:str(100),filename:str(200),mimeType:mime,sizeBytes:{type:'integer',minimum:1,maximum:5242880},sha256:{type:'string',pattern:'^[0-9a-f]{64}$'}}),response:{200:historicalReceipt,...errors}}},async(req,reply)=>{
  const a=await staffActor(req),p=req.params,b=req.body;reply.header('Cache-Control','no-store');
  const filename=b.filename.replace(/[\\/\x00-\x1f\x7f]/g,'_');
  try{
   const v=(await pool.query('SELECT public.ops_step_evidence_receipt($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11) result',[a.id,p.id,p.stepId,b.requestKey,b.planRevision,b.executionVersion,b.documentType,filename,b.mimeType,b.sizeBytes,b.sha256])).rows[0].result;
   if(!v||!sameId(v.shipmentId,p.id)||!sameId(v.stepId,p.stepId)||!sameId(v.requestKey,b.requestKey)||v.planRevision!==b.planRevision||v.executionVersion!==b.executionVersion||v.documentType!==b.documentType||typeof v.documentVersionId!=='string'||!uuid.test(v.documentVersionId)||typeof v.currentlyClean!=='boolean'||typeof v.linked!=='boolean')throw new ApiError(503,'step_evidence_receipt_unavailable');
   return v;
  }catch(e){fail(e)}
 });
 app.get<{Params:{id:string};Querystring:{after?:string;limit?:string}}>('/api/v1/shipments/:id/step-evidence-history',{schema:{security,params:obj({id}),querystring:historicalQuery,response:{200:historicalPage,...errors}}},async(req,reply)=>{
  const a=await staffActor(req);reply.header('Cache-Control','no-store');
  try{return (await pool.query('SELECT public.ops_step_evidence_history($1,$2,$3,$4) result',[a.id,req.params.id,req.query.after??null,Number(req.query.limit??50)])).rows[0].result}catch(e){fail(e)}
 });
 app.get<{Params:Params;Querystring:Query}>(base+'/eligible-assignees',{schema:{security,params,querystring:query,response:{200:obj({...scope,ownerKind:{type:'string',enum:['manager','operations']},currentAssignee:nullableId,canClear:flag,items:arr(obj({id,displayName:{type:'string',nullable:true}})),hasMore:flag}),...errors}}},async(req,reply)=>{
  const a=await staffActor(req),q=req.query;reply.header('Cache-Control','no-store');
  return read('ops_step_assignees',a.id,req.params,revision(q.planRevision),revision(q.executionVersion),q.after??null,Number(q.limit??50));
 });
 app.get<{Params:Params;Querystring:Query}>(base+'/evidence',{schema:{security,params,querystring:query,response:{200:obj({...scope,requirements:arr(obj({documentType:str(100),required:flag}),30),items:arr(obj({documentVersionId:id,documentType:str(100),filename:str(200),mimeType:mime,sizeBytes:{type:'string',pattern:'^[1-9][0-9]{0,6}$'},uploadedAt:{type:'string',format:'date-time'}})),hasMore:flag}),...errors}}},async(req,reply)=>{
  const a=await staffActor(req),q=req.query;reply.header('Cache-Control','no-store');
  return read('ops_step_evidence',a.id,req.params,revision(q.planRevision),revision(q.executionVersion),q.after??null,Number(q.limit??50));
 });
 app.post<{Params:Params;Body:Upload}>(base+'/evidence',{bodyLimit:7100000,config:{rateLimit:{max:8,timeWindow:'1 minute'}},schema:{security,params,body:obj({planRevision:integer,executionVersion:integer,documentType:str(100),requestKey:id,filename:str(200),mimeType:mime,base64:str(6990508)}),response:{200:receipt,201:receipt,...errors}}},async(req,reply)=>{
  const a=await staffActor(req),p=req.params,b=req.body;reply.header('Cache-Control','no-store');
  const plan=revision(b.planRevision),run=revision(b.executionVersion);
  // Authenticate and authorize the exact current Step before scanning or
  // writing encrypted storage. SQL repeats the checks under its listing lock.
  const current=await read('ops_step_evidence',a.id,p,plan,run,null,1);
  if(!Array.isArray(current.requirements)||!current.requirements.some((q:{documentType:string})=>q.documentType===b.documentType))throw new ApiError(422,'step_evidence_invalid');
  if(!store)throw new ApiError(503,'document_storage_unavailable');
  const filename=b.filename.replace(/[\\/\x00-\x1f\x7f]/g,'_');
  if(!filename.trim())throw new ApiError(400,'invalid_request');
  const data=decodeEvidence(b.base64,b.mimeType);
  const saved=await store.save(data,b.mimeType);
  if(saved.sha256!==createHash('sha256').update(data).digest('hex')){await discardNew(store,saved.storageKey,req);throw new ApiError(503,'evidence_corrupt')}
  let rejected=false;
  try{
   const raw=await tx(pool,async c=>{
    try{return (await c.query('SELECT public.ops_step_evidence_upload($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13) result',[a.id,p.id,p.stepId,plan,run,b.documentType,b.requestKey,filename,b.mimeType,data.length,saved.sha256,saved.storageKey,saved.keyId])).rows[0].result}
    catch(e){rejected=['42501','P0002','55000','22023','22P02','23514','40001','23505','40P01','55P03','P0001'].includes((e as {code?:string})?.code??'');throw e}
   });
   const result=validStepReceipt(raw,p,b.documentType);
   if(result.replayed)await discardNew(store,saved.storageKey,req);
   return reply.code(result.replayed?200:201).send(result);
  }catch(e){
   if(rejected)await discardNew(store,saved.storageKey,req);
   else req.log.warn({code:'step_evidence_storage_reconciliation_required',requestId:req.id});
   fail(e);
  }
 });
}
