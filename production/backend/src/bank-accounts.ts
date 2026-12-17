import type {FastifyInstance,FastifyReply} from 'fastify';
import type {Pool} from 'pg';
import {createHash,createHmac} from 'node:crypto';
import {actor,customer,staff,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
import {encryptSnapshot,decryptSnapshot,evidenceStore,MAX_BYTES,type EvidenceStore} from './kyc-evidence.js';
import {apiErrorResponse} from './admin-read-contracts.js';
const security=[{bearerAuth:[]}];
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const string={type:'string'};
const nullable={type:'string',nullable:true};
const version={type:'integer',minimum:1};
const status={type:'string',enum:['pending','verified','returned','rejected']};
const params={type:'object',required:['id'],properties:{id:uuid}};
const object=(properties:Record<string,unknown>)=>({type:'object',required:Object.keys(properties),properties,additionalProperties:false});
const page=(item:Record<string,unknown>)=>object({items:{type:'array',items:object(item)},nextCursor:nullable});
const errors=Object.fromEntries([400,401,403,404,409,422,429,500,503].map(code=>[code,apiErrorResponse]));
const receipt=object({id:string,status,version,replayed:{type:'boolean'}});
const responses={
 list:{200:page({id:string,bankName:string,bankCountryId:string,accountHolderName:string,bankBranch:nullable,swiftCode:nullable,lastFour:nullable,status,version,decisionReason:nullable,submittedAt:string,
 verificationHistory:{type:'array',maxItems:20,items:object({event:{type:'string',enum:['bank_account.add','bank_account.resubmit','bank_account.verify','bank_account.reject','bank_account.return','bank_account.remove']},recordedAt:string,version})},
 verificationHistoryHasMore:{type:'boolean'},isDefault:{type:'boolean'}}),...errors},
 history:{200:page({id:uuid,accountId:uuid,currentBankName:string,currentLastFour:nullable,currentlyActive:{type:'boolean'},
 event:{type:'string',enum:['bank_account.add','bank_account.resubmit','bank_account.verify','bank_account.reject','bank_account.return','bank_account.remove']},recordedAt:string,version}),...errors},
 add:{200:receipt,201:receipt,...errors},
 remove:{200:object({id:string,version,removed:{type:'boolean'}}),...errors},
 setDefault:{200:object({id:string,version,isDefault:{type:'boolean',enum:[true]},replayed:{type:'boolean'}}),...errors},
 queue:{200:page({id:string,partyNumber:string,partyName:string,bankName:string,bankCountry:string,lastFour:nullable,status,version,submittedAt:string}),...errors},
 detail:{200:object({id:string,partyNumber:string,partyName:string,partyLegalName:string,bankName:string,bankCountry:string,accountHolderName:string,bankBranch:nullable,swiftCode:nullable,lastFour:nullable,status,version,isActive:{type:'boolean'},decisionReason:nullable,submittedAt:string,accountNumber:nullable,iban:nullable,proofMimeType:nullable}),...errors},
 decision:{200:object({id:string,status,version}),...errors},
 proof:{200:{content:{'application/pdf':{schema:{type:'string',format:'binary'}},'image/jpeg':{schema:{type:'string',format:'binary'}},'image/png':{schema:{type:'string',format:'binary'}}}},...errors},
};

// D01: maintained initial IBAN national formats. Source: SWIFT ISO 13616 registry,
// September 2026 release 103; UAE central bank IBAN guidance. Unlisted formats
// retain generic structural checks and mandatory human proof review, not automatic approval.
const nationalIban:Readonly<Record<string,RegExp>>=Object.freeze({
 AE:/^AE[0-9]{21}$/, GB:/^GB[0-9]{2}[A-Z]{4}[0-9]{14}$/,
 DE:/^DE[0-9]{20}$/, SA:/^SA[0-9]{4}[A-Z0-9]{18}$/,
 BH:/^BH[0-9]{2}[A-Z]{4}[A-Z0-9]{14}$/, QA:/^QA[0-9]{2}[A-Z]{4}[A-Z0-9]{21}$/,
 KW:/^KW[0-9]{2}[A-Z]{4}[A-Z0-9]{22}$/, OM:/^OM[0-9]{2}[A-Z0-9]{19}$/,
});
/** ISO 13616 mod-97 check, plus known national format where maintained. */
export function validIban(iban:string):boolean{
 if(!/^[A-Z]{2}[0-9]{2}[A-Z0-9]{11,30}$/.test(iban))return false;
 const format=nationalIban[iban.slice(0,2)];
 if(format&&!format.test(iban))return false;
 let rest=0;
 for(const ch of iban.slice(4)+iban.slice(0,4))for(const digit of String(parseInt(ch,36)))rest=(rest*10+Number(digit))%97;
 return rest===1;
}
const compact=(value:string|undefined)=>value?.replace(/[\s-]/g,'').toUpperCase()||undefined;

/** Keyed, so the stored value cannot be matched by guessing account numbers. */
function fingerprint(country:string,identifier:string,env=process.env){
 const hex=env.KYC_ENCRYPTION_KEY_HEX;
 if(!hex||!/^[a-fA-F0-9]{64}$/.test(hex))throw new ApiError(503,'kyc_encryption_unavailable');
 return createHmac('sha256',Buffer.from(hex,'hex')).update('bank-fingerprint-v1|'+country.toLowerCase()+'|'+identifier).digest('hex');
}

function fail(e:unknown):never{
 const {code,message}=e as {code?:string;message?:string};
 if(code==='42501')throw new ApiError(403,'bank_account_forbidden');
 if(code==='P0002')throw new ApiError(404,'not_found');
 if(code==='23505')throw new ApiError(409,'bank_account_exists');
 if(code==='55006')throw new ApiError(409,'withdrawal_open');
 if(['40001','40P01','55P03'].includes(code??''))throw new ApiError(409,'stale_bank_account');
 if(code==='23514'&&['bank_country_restricted','invalid_bank_proof','party_not_eligible','iban_country_mismatch','fresh_bank_proof_required'].includes(message??''))throw new ApiError(422,message!);
 if(code==='22023')throw new ApiError(400,'invalid_request');
 throw e;
}

/** Returns a private document as a download, after checking it is the stored one. */
export async function sendEvidence(reply:FastifyReply,store:EvidenceStore|undefined,v:{storage_key:string;encryption_key_id:string;sha256:string;mime_type:string;size_bytes:string},name:string){
 if(!store?.read)throw new ApiError(503,'document_storage_unavailable');
 let bytes:Buffer;
 try{bytes=await store.read(v.storage_key,v.encryption_key_id,v.sha256.trim())}catch{throw new ApiError(503,'evidence_unavailable')}
 if(bytes.length<1||bytes.length>MAX_BYTES||String(bytes.length)!==v.size_bytes)throw new ApiError(503,'evidence_corrupt');
 const extension=({'application/pdf':'pdf','image/jpeg':'jpg','image/png':'png'} as Record<string,string>)[v.mime_type];
 if(!extension)throw new ApiError(503,'evidence_corrupt');
 return reply.header('Content-Disposition','attachment; filename="'+name+'.'+extension+'"').header('X-Content-Type-Options','nosniff').type(v.mime_type).send(bytes);
}

// Validate the database result before the surrounding transaction can commit.
// Do not infer a successful command from a malformed or foreign receipt.
export function validateBankingReceipt<T>(value:T,states:readonly string[],expectedId?:string,replayRequired=true):T{
 const v=value as unknown as Record<string,unknown>|null;
 if(!v||typeof v!=='object'||Array.isArray(v)||typeof v.id!=='string'||
 !new RegExp(uuid.pattern).test(v.id)||(expectedId!==undefined&&v.id.toLowerCase()!==expectedId.toLowerCase())||
 typeof v.status!=='string'||!states.includes(v.status)||typeof v.version!=='number'||
 !Number.isInteger(v.version)||v.version<1||v.version>2147483647||
 (replayRequired&&typeof v.replayed!=='boolean'))throw new ApiError(503,'invalid_banking_receipt');
 return value;
}

export function validateBankPreference(value:unknown,id:string,version:number,remove:boolean){
 const v=value as Record<string,unknown>|null;
 if(!v||typeof v.id!=='string'||v.id.toLowerCase()!==id.toLowerCase()||
 typeof v.version!=='number'||!Number.isInteger(v.version)||v.version<1||v.version>2147483647||
 (remove?(v.removed!==true||v.version!==version+1):(v.isDefault!==true||typeof v.replayed!=='boolean'||v.version!==version)))
 throw new ApiError(503,'invalid_banking_receipt');
 return value;
}
export function validateProofReceipt<T>(value:T):T{
 const v=value as unknown as Record<string,unknown>|null;
 if(!v||typeof v.documentVersionId!=='string'||!new RegExp(uuid.pattern).test(v.documentVersionId))
 throw new ApiError(503,'invalid_banking_receipt');
 return value;
}
export function validateBankingInput(texts:(string|undefined)[],day?:string,version?:number){
 if(texts.some(s=>s!==undefined&&/\u0000|[\uD800-\uDFFF]/u.test(s))||
 (day!==undefined&&(!/^\d{4}-\d{2}-\d{2}$/.test(day)||day.startsWith('0000')||!Number.isFinite(Date.parse(day))||new Date(day).toISOString().slice(0,10)!==day))||
 (version!==undefined&&(!Number.isInteger(version)||version<1||version>2147483647)))
 throw new ApiError(400,'invalid_request');
}
interface NewAccount{bankCountryId:string;bankName:string;accountHolderName:string;bankBranch?:string;accountNumber?:string;iban?:string;swiftCode:string;proofDocumentVersionId:string}

/** Issue #136 gap 8b: records a refused proof download of a known version. It runs in its own statement, because the refusal rolled back its transaction. */
export type ProofKind='topup'|'bank_account'|'payout';
export async function logDeniedProofAccess(pool:Pool,actorId:string,kind:ProofKind,id:string,requestId:string){
 await pool.query('SELECT public.manual_bank_proof_access_denied($1,$2,$3,$4)',[actorId,kind,id,requestId]);
}

export function registerBankAccounts(app:FastifyInstance,pool:Pool,verify:Verify,store:EvidenceStore|undefined=evidenceStore()){
 const call=async(sql:string,values:unknown[])=>{try{return (await pool.query(sql,values)).rows[0].result}catch(e){fail(e)}};
 const after={type:'object',additionalProperties:false,properties:{after:uuid}};

 app.get<{Querystring:{after?:string}}>('/api/v1/me/bank-accounts',{schema:{security,querystring:after,response:responses.list}},async(req,reply)=>{
  const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
  return call('SELECT public.bank_account_list($1,$2) result',[a.id,req.query.after??null]);
 });

 app.get<{Querystring:{before?:string}}>('/api/v1/me/bank-accounts/history',{schema:{security,querystring:{type:'object',additionalProperties:false,properties:{before:uuid}},response:responses.history}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');
  const a=await actor(req,pool,verify);customer(a);
  return call('SELECT public.investor_bank_history($1,$2) result',[a.id,req.query.before??null]);
 });

 const text=(max:number)=>({type:'string',minLength:1,maxLength:max,pattern:'\\S'});
 app.post<{Body:NewAccount}>('/api/v1/me/bank-accounts',{config:{rateLimit:{max:10,timeWindow:'1 minute'}},schema:{security,response:responses.add,body:{type:'object',additionalProperties:false,required:['bankCountryId','bankName','accountHolderName','swiftCode','proofDocumentVersionId'],properties:{bankCountryId:uuid,bankName:text(200),accountHolderName:text(200),bankBranch:text(200),accountNumber:text(50),iban:text(50),swiftCode:text(20),proofDocumentVersionId:uuid}}}},async(req,reply)=>{
  const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
  validateBankingInput([req.body.bankName,req.body.accountHolderName,req.body.bankBranch,req.body.accountNumber,req.body.iban,req.body.swiftCode]);
  const b=req.body,iban=compact(b.iban),number=compact(b.accountNumber),swift=compact(b.swiftCode)??'';
  if(!iban&&!number)throw new ApiError(400,'account_number_or_iban_required');
  if(iban&&!validIban(iban))throw new ApiError(400,'invalid_iban');
  if(number&&!/^[A-Z0-9]{4,34}$/.test(number))throw new ApiError(400,'invalid_account_number');
  if(!/^[A-Z]{6}[A-Z0-9]{2}([A-Z0-9]{3})?$/.test(swift))throw new ApiError(400,'invalid_swift_code');
  const identifier=iban??number!;
  const sealedNumber=number?encryptSnapshot(number):undefined,sealedIban=iban?encryptSnapshot(iban):undefined;
  const result=await tx(pool,async c=>{try{return validateBankingReceipt((await c.query('SELECT public.bank_account_add_with_branch($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13) result',[a.id,b.bankCountryId,b.bankName,b.accountHolderName,sealedNumber?.bytes??null,sealedIban?.bytes??null,identifier.slice(-4),fingerprint(b.bankCountryId,identifier),(sealedNumber??sealedIban)!.keyId,swift,b.proofDocumentVersionId,b.bankBranch??null,iban?.slice(0,2)??null])).rows[0].result,['pending','verified','returned','rejected'])}catch(e){fail(e)}});
  return reply.code(result.replayed?200:201).send(result);
 });

 app.post<{Params:{id:string};Body:{version:number}}>('/api/v1/me/bank-accounts/:id/remove',{schema:{security,params,response:responses.remove,body:{type:'object',additionalProperties:false,required:['version'],properties:{version}}}},async(req,reply)=>{
  const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
  validateBankingInput([],undefined,req.body.version);
  return tx(pool,async c=>{try{return validateBankPreference((await c.query('SELECT public.bank_account_remove($1,$2,$3) result',[a.id,req.params.id,req.body.version])).rows[0].result,req.params.id,req.body.version,true)}catch(e){fail(e)}});
 });

 app.post<{Params:{id:string};Body:{version:number}}>('/api/v1/me/bank-accounts/:id/default',{schema:{security,params,response:responses.setDefault,body:{type:'object',additionalProperties:false,required:['version'],properties:{version:{...version,maximum:2147483647}}}}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');
  const a=await actor(req,pool,verify);customer(a);
  validateBankingInput([],undefined,req.body.version);
  return tx(pool,async c=>{try{return validateBankPreference((await c.query('SELECT public.bank_account_set_default($1,$2,$3) result',[a.id,req.params.id,req.body.version])).rows[0].result,req.params.id,req.body.version,false)}catch(e){fail(e)}});
 });

 app.get<{Querystring:{status?:string;after?:string}}>('/api/v1/staff/bank-accounts',{schema:{security,response:responses.queue,querystring:{type:'object',additionalProperties:false,properties:{status,after:uuid}}}},async(req,reply)=>{
  const a=await actor(req,pool,verify);staff(a,'bank.verify');reply.header('Cache-Control','no-store');
  return call('SELECT public.bank_account_queue($1,$2,$3) result',[a.id,req.query.status??'pending',req.query.after??null]);
 });

 app.get<{Params:{id:string}}>('/api/v1/staff/bank-accounts/:id',{schema:{security,params,response:responses.detail}},async(req,reply)=>{
  const a=await actor(req,pool,verify);staff(a,'bank.verify');reply.header('Cache-Control','no-store');
  const {accountCiphertext,ibanCiphertext,keyId,...row}=await call('SELECT public.bank_account_detail($1,$2,$3) result',[a.id,req.params.id,req.id]);
  const open=(value:string|null)=>{
   if(value===null)return null;
   const bytes=Buffer.from(value,'base64');
   return String(decryptSnapshot(bytes,keyId,createHash('sha256').update(bytes).digest('hex')));
  };
  return {...row,accountNumber:open(accountCiphertext),iban:open(ibanCiphertext)};
 });

 app.get<{Params:{id:string}}>('/api/v1/staff/bank-accounts/:id/proof',{schema:{security,params,response:responses.proof}},async(req,reply)=>{
  const a=await actor(req,pool,verify);
  try{staff(a,'bank.verify')}catch(e){if(e instanceof ApiError&&e.statusCode===403)await logDeniedProofAccess(pool,a.id,'bank_account',req.params.id,req.id);throw e}
  reply.header('Cache-Control','no-store');
  let v;try{v=await call('SELECT public.bank_account_proof($1,$2,$3) result',[a.id,req.params.id,req.id])}
  catch(e){if(e instanceof ApiError&&e.statusCode===403)await logDeniedProofAccess(pool,a.id,'bank_account',req.params.id,req.id);throw e}
  return sendEvidence(reply,store,v,'bank-proof');
 });

 app.post<{Params:{id:string};Body:{version:number;action:string;reason:string}}>('/api/v1/staff/bank-accounts/:id/decision',{schema:{security,params,response:responses.decision,body:{type:'object',additionalProperties:false,required:['version','action','reason'],properties:{version,action:{type:'string',enum:['verify','reject','return']},reason:{type:'string',minLength:1,maxLength:1000,pattern:'\\S'}}}}},async(req,reply)=>{
  const a=await actor(req,pool,verify);staff(a,'bank.verify');reply.header('Cache-Control','no-store');
  validateBankingInput([req.body.reason],undefined,req.body.version);
  return tx(pool,async c=>{try{return validateBankingReceipt((await c.query('SELECT public.bank_account_decide($1,$2,$3,$4,$5) result',[a.id,req.params.id,req.body.version,req.body.action,req.body.reason])).rows[0].result,['verified','rejected','returned'],req.params.id,false)}catch(e){fail(e)}});
 });
}
