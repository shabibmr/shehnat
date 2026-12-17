import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,customer,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
import {decodeEvidence,evidenceStore,type EvidenceStore} from './kyc-evidence.js';
import {apiErrorResponse} from './admin-read-contracts.js';
const security=[{bearerAuth:[]}];
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const string={type:'string'};
const object=(properties:Record<string,unknown>)=>({type:'object',required:Object.keys(properties),properties,additionalProperties:false});
const errors=Object.fromEntries([400,401,403,404,409,422,429,500,503].map(code=>[code,apiErrorResponse]));
const instructions={type:'object',additionalProperties:false,required:['beneficiaryName','bankName','accountNumber'],properties:{beneficiaryName:string,bankName:string,accountNumber:string,swiftCode:string}};
const receipt={type:'object',additionalProperties:false,required:['id','status','amountCents','paymentReference','replayed'],properties:{id:string,status:{type:'string',enum:['awaiting_proof','awaiting_review']},amountCents:string,paymentReference:string,replayed:{type:'boolean'},instructions:{anyOf:[instructions,{type:'null'}]}}};
const proofReceipt=object({id:string,status:{type:'string',enum:['awaiting_review']},replayed:{type:'boolean',enum:[false]}});
const blocked=['party_not_eligible','party_restricted','bank_country_restricted','instructions_unavailable','proof_already_uploaded','funding_request_closed'];

function fail(e:unknown):never{
 const {code,message}=e as {code?:string;message?:string};
 if(code==='42501')throw new ApiError(403,'forbidden');
 if(code==='P0002')throw new ApiError(404,'not_found');
 if(code==='55000')throw new ApiError(503,'financial_execution_disabled');
 if(code==='22023')throw new ApiError(400,'invalid_request');
 if(code==='23514'&&blocked.includes(message??''))throw new ApiError(422,message!);
 if(code==='23505'||code==='40001')throw new ApiError(409,'stale_funding_request');
 throw e;
}

interface Create{amountCents:string}
interface Proof{filename:string;mimeType:string;base64:string}

// A request and its proof never credit the wallet. Staff approval is the only credit.
export function registerInvestorFunding(app:FastifyInstance,pool:Pool,verify:Verify,store:EvidenceStore|undefined=evidenceStore()){
 const write=(sql:string,values:unknown[])=>tx(pool,async c=>{try{return (await c.query(sql,values)).rows[0].result}catch(e){fail(e)}});
 app.post<{Body:Create}>('/api/v1/me/wallet/top-ups',{schema:{security,response:{200:receipt,201:receipt,...errors},body:{type:'object',additionalProperties:false,required:['amountCents'],properties:{amountCents:{type:'string',pattern:'^[1-9][0-9]{0,11}$'}}}}},async(req,reply)=>{
  const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
  const key=req.headers['idempotency-key'];
  if(typeof key!=='string'||!/^[A-Za-z0-9_.:-]{1,100}$/.test(key))throw new ApiError(400,'idempotency_key_required');
  const result=await write('SELECT public.investor_funding_request_create($1,$2,$3,$4) result',[a.id,req.body.amountCents,key,req.id]);
  return reply.code(result.replayed?200:201).send(result);
 });
 app.post<{Params:{id:string};Body:Proof}>('/api/v1/me/wallet/top-ups/:id/proof',{bodyLimit:7100000,config:{rateLimit:{max:8,timeWindow:'1 minute'}},schema:{security,params:{type:'object',required:['id'],properties:{id:uuid}},response:{201:proofReceipt,...errors},body:{type:'object',additionalProperties:false,required:['filename','mimeType','base64'],properties:{filename:{type:'string',minLength:1,maxLength:200,pattern:'\\S'},mimeType:{type:'string',enum:['application/pdf','image/jpeg','image/png']},base64:{type:'string',minLength:1,maxLength:6990508}}}}},async(req,reply)=>{
  const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
  if(!store)throw new ApiError(503,'document_storage_unavailable');
  const b=req.body,data=decodeEvidence(b.base64,b.mimeType);
  const saved=await store.save(data,b.mimeType);
  const result=await write('SELECT public.investor_funding_upload_proof($1,$2,$3,$4,$5,$6,$7,$8,$9) result',[a.id,req.params.id,b.filename.replace(/[\\/\x00-\x1f]/g,'_'),b.mimeType,data.length,saved.sha256,saved.storageKey,saved.keyId,req.id]);
  return reply.code(201).send(result);
 });
}
