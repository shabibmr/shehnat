import type {FastifyInstance,FastifyRequest} from 'fastify';
import type {Pool} from 'pg';
import {createHash} from 'node:crypto';
import {actor,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
import {decodeEvidence,evidenceStore,type EvidenceStore} from './kyc-evidence.js';
import {apiErrorResponse} from './admin-read-contracts.js';

const id={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const str=(maxLength:number)=>({type:'string',minLength:1,maxLength});
const obj=(properties:Record<string,unknown>,required=Object.keys(properties))=>({type:'object',additionalProperties:false,properties,required});
const errors=Object.fromEntries([400,401,403,404,409,413,422,429,500,503].map(s=>[s,apiErrorResponse]));
const mime={type:'string',enum:['application/pdf','image/jpeg','image/png']};
const flag={type:'boolean'},params=obj({id}),security=[{bearerAuth:[]}];
const receipt=obj({shipmentId:id,documentVersionId:id,scanStatus:{type:'string',enum:['clean']},replayed:flag});
const query=obj({after:id,limit:{type:'string',pattern:'^([1-9]|[1-9][0-9]|100)$'}},[]);
const path='/api/v1/shipments/:id/expense-evidence';
type Params={id:string};
type Query={after?:string;limit?:string};
type Upload={requestKey:string;filename:string;mimeType:string;base64:string};
const uuid=new RegExp(id.pattern);
function fail(e:unknown):never{
 if(e instanceof ApiError)throw e;
 const code=(e as {code?:string})?.code;
 if(code==='42501')throw new ApiError(403,'forbidden');
 if(code==='P0002')throw new ApiError(404,'not_found');
 if(code==='22023'||code==='22P02')throw new ApiError(400,'invalid_request');
 if(code==='23514')throw new ApiError(422,'expense_evidence_invalid');
 if(['40001','23505','40P01','55P03','P0001'].includes(code??''))throw new ApiError(409,'expense_rejected');
 if(code==='55000')throw new ApiError(503,'financial_execution_disabled');
 throw e;
}
function checkedReceipt(value:unknown,shipmentId:string){
 if(!value||typeof value!=='object'||Array.isArray(value))throw new ApiError(503,'expense_evidence_receipt_unavailable');
 const v=value as Record<string,unknown>;
 if(typeof v.shipmentId!=='string'||v.shipmentId.toLowerCase()!==shipmentId.toLowerCase()||typeof v.documentVersionId!=='string'||!uuid.test(v.documentVersionId)||v.scanStatus!=='clean'||typeof v.replayed!=='boolean')throw new ApiError(503,'expense_evidence_receipt_unavailable');
 return {shipmentId:v.shipmentId,documentVersionId:v.documentVersionId,scanStatus:'clean',replayed:v.replayed};
}
async function discardNew(store:EvidenceStore,key:string,req:FastifyRequest){
 try{await store.remove(key)}catch{req.log.warn({code:'expense_evidence_orphan_reconciliation_required',requestId:req.id})}
}
export function registerExpenseEvidence(app:FastifyInstance,pool:Pool,verify:Verify,store:EvidenceStore|undefined=evidenceStore()){
 const staffActor=async(req:FastifyRequest)=>{const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'staff_required');return a};
 async function read(actorId:string,shipmentId:string,after:string|null,limit:number){
  try{return (await pool.query('SELECT public.ops_expense_evidence($1,$2,$3,$4) result',[actorId,shipmentId,after,limit])).rows[0].result}catch(e){fail(e)}
 }
 app.get<{Params:Params;Querystring:Query}>(path,{schema:{security,params,querystring:query,response:{200:obj({shipmentId:id,items:{type:'array',maxItems:100,items:obj({documentVersionId:id,filename:str(200),mimeType:mime,sizeBytes:{type:'string',pattern:'^[1-9][0-9]{0,6}$'},uploadedAt:{type:'string',format:'date-time'}})},hasMore:flag}),...errors}}},async(req,reply)=>{
  const a=await staffActor(req);reply.header('Cache-Control','no-store');
  return read(a.id,req.params.id,req.query.after??null,Number(req.query.limit??50));
 });
 app.post<{Params:Params;Body:Upload}>(path,{bodyLimit:7100000,config:{rateLimit:{max:8,timeWindow:'1 minute'}},schema:{security,params,body:obj({requestKey:id,filename:str(200),mimeType:mime,base64:str(6990508)}),response:{200:receipt,201:receipt,...errors}}},async(req,reply)=>{
  const a=await staffActor(req),shipmentId=req.params.id,b=req.body;reply.header('Cache-Control','no-store');
  await read(a.id,shipmentId,null,1);
  if(!store)throw new ApiError(503,'document_storage_unavailable');
  const filename=b.filename.replace(/[\\/\x00-\x1f\x7f]/g,'_');
  if(!filename.trim())throw new ApiError(400,'invalid_request');
  const data=decodeEvidence(b.base64,b.mimeType),saved=await store.save(data,b.mimeType);
  if(saved.sha256!==createHash('sha256').update(data).digest('hex')){await discardNew(store,saved.storageKey,req);throw new ApiError(503,'evidence_corrupt')}
  let rejected=false;
  try{
   const raw=await tx(pool,async c=>{
    try{return (await c.query('SELECT public.ops_expense_evidence_upload($1,$2,$3,$4,$5,$6,$7,$8,$9) result',[a.id,shipmentId,b.requestKey,filename,b.mimeType,data.length,saved.sha256,saved.storageKey,saved.keyId])).rows[0].result}
    catch(e){rejected=['42501','P0002','55000','22023','22P02','23514','40001','23505','40P01','55P03','P0001'].includes((e as {code?:string})?.code??'');throw e}
   });
   const result=checkedReceipt(raw,shipmentId);
   if(result.replayed)await discardNew(store,saved.storageKey,req);
   return reply.code(result.replayed?200:201).send(result);
  }catch(e){
   if(rejected)await discardNew(store,saved.storageKey,req);
   else req.log.warn({code:'expense_evidence_storage_reconciliation_required',requestId:req.id});
   fail(e);
  }
 });
}
