import type {FastifyInstance} from 'fastify';
import type {Pool,PoolClient} from 'pg';
import {actor,staff,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
import {decodeEvidence,evidenceStore,type EvidenceStore} from './kyc-evidence.js';
import {apiErrorResponse} from './admin-read-contracts.js';
import {logDeniedProofAccess,sendEvidence,validateBankingReceipt,validateProofReceipt,validateBankingInput} from './bank-accounts.js';

const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const string={type:'string'},boolean={type:'boolean'},integer={type:'integer'},nullableString={type:'string',nullable:true};
const cents={type:'string',pattern:'^[0-9]+$'};
const version={type:'integer',minimum:1};
const object=(properties:Record<string,unknown>,required=Object.keys(properties))=>({type:'object',additionalProperties:false,required,properties});
const errors=Object.fromEntries([400,401,403,404,409,422,429,500,503].map(c=>[c,apiErrorResponse]));
const ok=(schema:object)=>({200:schema,...errors});
const security=[{bearerAuth:[]}];
const download={200:{content:{'application/pdf':{schema:{type:'string',format:'binary'}},'image/jpeg':{schema:{type:'string',format:'binary'}},'image/png':{schema:{type:'string',format:'binary'}}}},...errors};
const params=object({id:uuid});
const status={type:'string',enum:['pending','review','approved','rejected','processing','paid','failed','cancelled']};
const detail=object({id:uuid,status,version:integer,amountCents:cents,enabled:boolean,partyNumber:string,partyName:string,partyLegalName:string,
 bankAccountId:uuid,bankVersion:{...version,nullable:true},bankName:nullableString,lastFour:nullableString,blockedReason:nullableString,bankReference:nullableString,
 sentOn:nullableString,sentAt:nullableString,sentByYou:boolean,claimedAt:nullableString,claimedByYou:boolean,proofMimeType:nullableString,failureReason:nullableString,failedByYou:boolean,
 confirmedAt:nullableString,canClaim:boolean,canRelease:boolean,canRecordSent:boolean,canRecordFailure:boolean,canDismissFailure:boolean,canConfirm:boolean,canCancel:boolean});

function fail(e:unknown):never{
 if(e instanceof ApiError)throw e;
 const code=(e as {code?:string}).code,message=(e as {message?:string}).message??'';
 if(code==='42501')throw new ApiError(403,['independent_approval_required','payout_claimed_by_another','owner_required'].includes(message)?message:'withdrawal_forbidden');
 if(code==='P0002')throw new ApiError(404,'not_found');
 if(code==='55000')throw new ApiError(503,'financial_execution_disabled');
 if(code==='22023')throw new ApiError(400,'invalid_request');
 if(code==='23514'&&['destination_changed','party_not_eligible','party_restricted','bank_country_restricted','invalid_payout_proof'].includes(message))throw new ApiError(422,message);
 if(code==='23505'&&message==='duplicate_bank_reference')throw new ApiError(409,message);
 if(code==='40001')throw new ApiError(409,'stale_withdrawal');
 throw e;
}

/** Recording and confirming Withdrawal bank transfers (ADR 0025). Every rule is enforced in PostgreSQL. */
export function registerManualPayouts(app:FastifyInstance,pool:Pool,verify:Verify,store:EvidenceStore|undefined=evidenceStore()){
 const base='/api/v1/staff/withdrawals/:id';
 const call=<T>(run:(c:PoolClient)=>Promise<T>)=>tx(pool,c=>run(c).catch(fail));
 const finance=async(req:Parameters<typeof actor>[0],reply:{header(k:string,v:string):unknown})=>{
  const a=await actor(req,pool,verify);staff(a,'treasury.manage');reply.header('Cache-Control','no-store');return a;
 };

 app.get<{Params:{id:string}}>(base+'/payout',{schema:{security,params,response:ok(detail)}},async(req,reply)=>{
  const a=await finance(req,reply);
  return call(async c=>(await c.query('SELECT public.withdrawal_payout_detail($1,$2) result',[a.id,req.params.id])).rows[0].result);
 });

 app.get<{Params:{id:string}}>(base+'/payout/proof',{schema:{security,params,response:download}},async(req,reply)=>{
  const a=await actor(req,pool,verify);
  const denied=()=>logDeniedProofAccess(pool,a.id,'payout',req.params.id,req.id);
  try{staff(a,'treasury.manage')}catch(e){if(e instanceof ApiError&&e.statusCode===403)await denied();throw e}
  reply.header('Cache-Control','no-store');
  let v;try{v=await call(async c=>(await c.query('SELECT public.withdrawal_payout_proof($1,$2,$3) result',[a.id,req.params.id,req.id])).rows[0].result)}
  catch(e){if(e instanceof ApiError&&e.statusCode===403)await denied();throw e}
  return sendEvidence(reply,store,v,'payout-proof');
 });

 app.post<{Params:{id:string};Body:{filename:string;mimeType:string;base64:string}}>(base+'/payout/proof',{bodyLimit:7100000,config:{rateLimit:{max:8,timeWindow:'1 minute'}},schema:{security,params,
  body:object({filename:{type:'string',minLength:1,maxLength:200},mimeType:{type:'string',enum:['application/pdf','image/jpeg','image/png']},
   base64:{type:'string',minLength:1,maxLength:7*1024*1024}}),
  response:{201:object({documentVersionId:uuid}),...errors}}},async(req,reply)=>{
  const a=await finance(req,reply);
  if(!store)throw new ApiError(503,'document_storage_unavailable');
  const b=req.body,filename=b.filename.replace(/[\\/\x00-\x1f]/g,'_');
  validateBankingInput([filename]);
  const data=decodeEvidence(b.base64,b.mimeType);
  const saved=await store.save(data,b.mimeType);
  // Like every evidence route, leave the stored object if the commit outcome is unknown.
  const result=await call(async c=>validateProofReceipt((await c.query('SELECT public.withdrawal_payout_upload_proof($1,$2,$3,$4,$5,$6,$7,$8) result',
   [a.id,req.params.id,filename,b.mimeType,data.length,saved.sha256,saved.storageKey,saved.keyId])).rows[0].result));
  return reply.code(201).send(result);
 });

 app.post<{Params:{id:string};Body:{version:number;action:string;bankReference?:string;sentOn?:string;proofDocumentVersionId?:string;reason?:string}}>(base+'/payout',{schema:{security,params,
  body:object({version,action:{type:'string',enum:['claim','release','sent','failed','dismiss_failure','confirm']},bankReference:{type:'string',minLength:1,maxLength:200},
   sentOn:{type:'string',format:'date'},proofDocumentVersionId:uuid,reason:{type:'string',minLength:1,maxLength:1000}},['version','action']),
  response:ok(object({id:uuid,status,version:integer,replayed:boolean}))}},async(req,reply)=>{
  const a=await finance(req,reply),b=req.body;
  validateBankingInput([b.bankReference,b.reason],b.sentOn,b.version);
  return call(async c=>validateBankingReceipt((await c.query('SELECT public.withdrawal_payout_command($1,$2,$3,$4,$5,$6,$7,$8,$9) result',
   [a.id,req.params.id,b.version,b.action,b.bankReference??null,b.sentOn??null,b.proofDocumentVersionId??null,b.reason??null,req.id])).rows[0].result,['pending','review','approved','rejected','processing','paid','failed','cancelled'],req.params.id));
 });
}
