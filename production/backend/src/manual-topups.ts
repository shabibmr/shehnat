import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,staff,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
import {decodeEvidence,evidenceStore,type EvidenceStore} from './kyc-evidence.js';
import {logDeniedProofAccess,sendEvidence,validateBankingReceipt,validateProofReceipt,validateBankingInput} from './bank-accounts.js';
import {apiErrorResponse} from './admin-read-contracts.js';
const security=[{bearerAuth:[]}];
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const string={type:'string'};
const nullable={type:'string',nullable:true};
const boolean={type:'boolean'};
const version={type:'integer',minimum:1};
const status={type:'string',enum:['pending','approved','rejected']};
const params={type:'object',required:['id'],properties:{id:uuid}};
const object=(properties:Record<string,unknown>)=>({type:'object',required:Object.keys(properties),properties,additionalProperties:false});
const errors=Object.fromEntries([400,401,403,404,409,422,429,500,503].map(code=>[code,apiErrorResponse]));
const receipt=object({id:string,status,version,replayed:boolean});
const item={id:string,partyNumber:string,partyName:string,amountCents:string,receivingAccountRef:string,bankReference:string,receivedOn:string,status,version,recordedBy:string,recordedAt:string,reversed:boolean};
const reversalItem={id:string,topupId:string,partyName:string,partyNumber:string,amountCents:string,bankReference:string,requestedByYou:boolean,insufficientFunds:boolean};
const nullableInteger={type:'integer',nullable:true};
const responses={
 options:{200:object({enabled:boolean,ownerApprovalCents:string,receivingAccounts:{type:'array',items:string}}),...errors},
 parties:{200:object({items:{type:'array',items:object({id:string,partyNumber:string,displayName:string,legalName:string,blockedReason:nullable})}}),...errors},
 proof:{201:object({documentVersionId:string}),...errors},
 record:{200:receipt,201:receipt,...errors},
 list:{200:object({items:{type:'array',items:object(item)},nextCursor:nullable}),...errors},
 detail:{200:object({...item,partyLegalName:string,payerName:string,payerNameConfirmed:boolean,proofMimeType:string,decidedAt:nullable,decisionReason:nullable,recordedByYou:boolean,ownerApprovalRequired:boolean,canDecide:boolean,canApprove:boolean,blockedReason:nullable}),...errors},
 decision:{200:receipt,...errors},
 reversals:{200:object({items:{type:'array',items:object(reversalItem)}}),...errors},
 reversal:{200:object({topupId:string,reversedAt:nullable,id:nullable,status:nullable,version:nullableInteger,reason:nullable,decisionReason:nullable,requestedByYou:boolean,insufficientFunds:boolean,ownerApprovalRequired:boolean,canRequest:boolean,canDecide:boolean,canApprove:boolean}),...errors},
 download:{200:{content:{'application/pdf':{schema:{type:'string',format:'binary'}},'image/jpeg':{schema:{type:'string',format:'binary'}},'image/png':{schema:{type:'string',format:'binary'}}}},...errors},
};
const blocked=['party_not_eligible','party_restricted','bank_country_restricted','invalid_receiving_account','invalid_topup_proof','topup_not_reversible','insufficient_wallet_funds','payer_confirmation_required'];

function fail(e:unknown):never{
 const {code,message}=e as {code?:string;message?:string};
 if(code==='42501')throw new ApiError(403,['independent_approval_required','owner_approval_required'].includes(message??'')?message!:'manual_topup_forbidden');
 if(code==='P0002')throw new ApiError(404,'not_found');
 if(code==='55000')throw new ApiError(503,'financial_execution_disabled');
 if(code==='22023')throw new ApiError(400,'invalid_request');
 if(code==='23514'&&blocked.includes(message??''))throw new ApiError(422,message!);
 if(code==='23505')throw new ApiError(409,'duplicate_bank_reference');
 if(['40001','40P01','55P03'].includes(code??''))throw new ApiError(409,'stale_topup');
 throw e;
}

interface Proof{partyId:string;filename:string;mimeType:string;base64:string}
interface Entry{partyId:string;amountCents:string;receivingAccountRef:string;bankReference:string;payerName:string;receivedOn:string;proofDocumentVersionId:string}
interface Decision{version:number;action:string;reason?:string;payerNameConfirmed?:boolean}

export function registerManualTopups(app:FastifyInstance,pool:Pool,verify:Verify,store:EvidenceStore|undefined=evidenceStore()){
 const base='/api/v1/staff/manual-topups';
 const call=async(sql:string,values:unknown[])=>{try{return (await pool.query(sql,values)).rows[0].result}catch(e){fail(e)}};
 const write=(sql:string,values:unknown[],expectedId?:string,checkReceipt=false)=>tx(pool,async c=>{try{const result=(await c.query(sql,values)).rows[0].result;return checkReceipt?validateBankingReceipt(result,['pending','approved','rejected'],expectedId):validateProofReceipt(result)}catch(e){fail(e)}});
 const finance=async(req:Parameters<typeof actor>[0])=>{const a=await actor(req,pool,verify);staff(a,'treasury.manage');return a};

 app.get(base+'/options',{schema:{security,response:responses.options}},async(req,reply)=>{
  const a=await finance(req);reply.header('Cache-Control','no-store');
  return call('SELECT public.manual_topup_options($1) result',[a.id]);
 });

 app.get<{Querystring:{q:string}}>(base+'/parties',{schema:{security,response:responses.parties,querystring:{type:'object',additionalProperties:false,required:['q'],properties:{q:{type:'string',minLength:2,maxLength:100}}}}},async(req,reply)=>{
  const a=await finance(req);reply.header('Cache-Control','no-store');
  validateBankingInput([req.query.q]);
  return call('SELECT public.manual_topup_parties($1,$2) result',[a.id,req.query.q]);
 });

 const text=(max:number)=>({type:'string',minLength:1,maxLength:max,pattern:'\\S'});
 app.post<{Body:Proof}>(base+'/proof',{bodyLimit:7100000,config:{rateLimit:{max:8,timeWindow:'1 minute'}},schema:{security,response:responses.proof,body:{type:'object',additionalProperties:false,required:['partyId','filename','mimeType','base64'],properties:{partyId:uuid,filename:text(200),mimeType:{type:'string',enum:['application/pdf','image/jpeg','image/png']},base64:{type:'string',minLength:1,maxLength:6990508}}}}},async(req,reply)=>{
  const a=await finance(req);reply.header('Cache-Control','no-store');
  if(!store)throw new ApiError(503,'document_storage_unavailable');
  const b=req.body,filename=b.filename.replace(/[\\/\x00-\x1f]/g,'_');
  validateBankingInput([filename]);
  // Nothing is stored for a party that cannot be credited, or while the switch is off.
  if(!(await call('SELECT public.manual_topup_options($1) result',[a.id])).enabled)throw new ApiError(503,'financial_execution_disabled');
  const data=decodeEvidence(b.base64,b.mimeType);
  const saved=await store.save(data,b.mimeType);
  const result=await write('SELECT public.manual_topup_upload_proof($1,$2,$3,$4,$5,$6,$7,$8) result',[a.id,b.partyId,filename,b.mimeType,data.length,saved.sha256,saved.storageKey,saved.keyId]);
  return reply.code(201).send(result);
 });

 app.post<{Body:Entry}>(base,{schema:{security,response:responses.record,body:{type:'object',additionalProperties:false,required:['partyId','amountCents','receivingAccountRef','bankReference','payerName','receivedOn','proofDocumentVersionId'],properties:{partyId:uuid,amountCents:{type:'string',pattern:'^[1-9][0-9]{0,10}$'},receivingAccountRef:text(200),bankReference:text(200),payerName:text(200),receivedOn:{type:'string',format:'date'},proofDocumentVersionId:uuid}}}},async(req,reply)=>{
  const a=await finance(req);reply.header('Cache-Control','no-store');
  const key=req.headers['idempotency-key'];
  if(typeof key!=='string'||!/^[A-Za-z0-9_.:-]{1,100}$/.test(key))throw new ApiError(400,'idempotency_key_required');
  const b=req.body;
  validateBankingInput([b.receivingAccountRef,b.bankReference,b.payerName],b.receivedOn);
  const result=await write('SELECT public.manual_topup_record($1,$2,$3,$4,$5,$6,$7,$8,$9,$10) result',[a.id,b.partyId,b.amountCents,b.receivingAccountRef,b.bankReference,b.payerName,b.receivedOn,b.proofDocumentVersionId,key,req.id],undefined,true);
  return reply.code(result.replayed?200:201).send(result);
 });

 app.get(base+'/funding-requests',{schema:{security,response:{200:object({items:{type:'array',items:object({id:string,partyId:string,partyNumber:string,partyName:string,partyLegalName:string,amountCents:string,receivingAccountRef:string,paymentReference:string,proofDocumentVersionId:string,proofMimeType:string,createdAt:string})}}),...errors}}},async(req,reply)=>{
  const a=await finance(req);reply.header('Cache-Control','no-store');
  return call('SELECT public.manual_topup_funding_queue($1) result',[a.id]);
 });
 app.get<{Params:{id:string}}>(base+'/funding-requests/:id/proof',{schema:{security,params,response:responses.download}},async(req,reply)=>{
  const a=await finance(req);reply.header('Cache-Control','no-store');
  return sendEvidence(reply,store,await call('SELECT public.manual_topup_funding_proof($1,$2,$3) result',[a.id,req.params.id,req.id]),'funding-proof');
 });

 app.get<{Querystring:{status?:string;after?:string}}>(base,{schema:{security,response:responses.list,querystring:{type:'object',additionalProperties:false,properties:{status,after:uuid}}}},async(req,reply)=>{
  const a=await finance(req);reply.header('Cache-Control','no-store');
  return call('SELECT public.manual_topup_list($1,$2,$3) result',[a.id,req.query.status??'pending',req.query.after??null]);
 });

 app.get<{Params:{id:string}}>(base+'/:id',{schema:{security,params,response:responses.detail}},async(req,reply)=>{
  const a=await finance(req);reply.header('Cache-Control','no-store');
  return call('SELECT public.manual_topup_detail($1,$2) result',[a.id,req.params.id]);
 });

 app.get<{Params:{id:string}}>(base+'/:id/proof',{schema:{security,params,response:responses.download}},async(req,reply)=>{
  const a=await actor(req,pool,verify);
  const denied=()=>logDeniedProofAccess(pool,a.id,'topup',req.params.id,req.id);
  try{staff(a,'treasury.manage')}catch(e){if(e instanceof ApiError&&e.statusCode===403)await denied();throw e}
  reply.header('Cache-Control','no-store');
  let v;try{v=await call('SELECT public.manual_topup_proof($1,$2,$3) result',[a.id,req.params.id,req.id])}catch(e){if(e instanceof ApiError&&e.statusCode===403)await denied();throw e}
  return sendEvidence(reply,store,v,'topup-proof');
 });

 app.post<{Params:{id:string};Body:Decision}>(base+'/:id/decision',{schema:{security,params,response:responses.decision,body:{type:'object',additionalProperties:false,required:['version','action'],properties:{version,action:{type:'string',enum:['approve','reject']},reason:{type:'string',maxLength:1000},payerNameConfirmed:{type:'boolean'}}}}},async(req,reply)=>{
  const a=await finance(req);reply.header('Cache-Control','no-store');
  validateBankingInput([req.body.reason],undefined,req.body.version);
  return write('SELECT public.manual_topup_decide($1,$2,$3,$4,$5,$6,$7) result',[a.id,req.params.id,req.body.version,req.body.action,req.body.reason??null,req.id,req.body.payerNameConfirmed===true],req.params.id,true);
 });

 app.get(base+'/reversals',{schema:{security,response:responses.reversals}},async(req,reply)=>{
  const a=await finance(req);reply.header('Cache-Control','no-store');
  return call('SELECT public.manual_topup_reversal_list($1) result',[a.id]);
 });

 app.get<{Params:{id:string}}>(base+'/:id/reversal',{schema:{security,params,response:responses.reversal}},async(req,reply)=>{
  const a=await finance(req);reply.header('Cache-Control','no-store');
  return call('SELECT public.manual_topup_reversal_detail($1,$2) result',[a.id,req.params.id]);
 });

 app.post<{Params:{id:string};Body:{reason:string}}>(base+'/:id/reversal',{schema:{security,params,response:responses.decision,body:{type:'object',additionalProperties:false,required:['reason'],properties:{reason:text(1000)}}}},async(req,reply)=>{
  const a=await finance(req);reply.header('Cache-Control','no-store');
  validateBankingInput([req.body.reason]);
  return write('SELECT public.manual_topup_reversal_request($1,$2,$3,$4) result',[a.id,req.params.id,req.body.reason,req.id],undefined,true);
 });

 app.post<{Params:{id:string};Body:Decision}>(base+'/reversals/:id/decision',{schema:{security,params,response:responses.decision,body:{type:'object',additionalProperties:false,required:['version','action'],properties:{version,action:{type:'string',enum:['approve','reject']},reason:{type:'string',maxLength:1000}}}}},async(req,reply)=>{
  const a=await finance(req);reply.header('Cache-Control','no-store');
  validateBankingInput([req.body.reason],undefined,req.body.version);
  return write('SELECT public.manual_topup_reversal_decide($1,$2,$3,$4,$5,$6) result',[a.id,req.params.id,req.body.version,req.body.action,req.body.reason??null,req.id],req.params.id,true);
 });
}
