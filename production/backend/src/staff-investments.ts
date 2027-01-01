import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,staff,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
import {decodeEvidence,evidenceStore,type EvidenceStore} from './kyc-evidence.js';
import {sendEvidence,validateBankingReceipt,validateProofReceipt,validateBankingInput} from './bank-accounts.js';
import {apiErrorResponse} from './admin-read-contracts.js';
// ADW-014: staff add an investment with the investor's signed consent. One staff
// member records it and a different one approves; the database posts the journal.
const security=[{bearerAuth:[]}];
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const string={type:'string'},nullable={type:'string',nullable:true},boolean={type:'boolean'},integer={type:'integer'};
const version={type:'integer',minimum:1};
const status={type:'string',enum:['pending','approved','rejected']};
const object=(properties:Record<string,unknown>,required=Object.keys(properties))=>({type:'object',required,properties,additionalProperties:false});
const params=object({id:uuid});
const errors=Object.fromEntries([400,401,403,404,409,422,429,500,503].map(code=>[code,apiErrorResponse]));
const receipt=object({id:string,status,version,replayed:boolean});
const item={id:string,partyId:string,partyNumber:string,partyName:string,listingNumber:string,dealName:string,amountCents:string,recordedAt:string,recordedByYou:boolean};
const file={schema:{type:'string',format:'binary'}};
const responses={
 options:{200:object({enabled:boolean,ownerApprovalCents:string,investor:{...object({partyId:string,partyNumber:string,displayName:string,legalName:string,walletBalanceCents:string,blockedReason:nullable}),nullable:true},
  deals:{type:'array',items:object({listingId:string,listingVersionId:string,number:string,name:string,brokerName:string,targetCents:string,remainingCents:string,minimumCents:string,investorProfitPct:string,cycleDays:integer,ruleCode:string,ruleRevision:integer,ownDeal:boolean})}}),...errors},
 consent:{201:object({documentVersionId:string}),...errors},
 record:{200:receipt,201:receipt,...errors},
 list:{200:object({items:{type:'array',items:object(item)},nextCursor:nullable}),...errors},
 detail:{200:object({...item,partyLegalName:string,listingId:string,status,version,recordedByName:string,decidedByName:nullable,consentSignedOn:string,consentMimeType:string,walletBalanceCents:string,decidedAt:nullable,decisionReason:nullable,
  transactionId:nullable,ownerApprovalRequired:boolean,enabled:boolean,canDecide:boolean,canApprove:boolean,blockedReason:nullable}),...errors},
 decision:{200:receipt,...errors},
 download:{200:{content:{'application/pdf':file,'image/jpeg':file,'image/png':file}},...errors},
};
const blocked=['party_not_eligible','investment_restricted','id_expired','deal_not_open','deal_terms_changed','own_deal','amount_outside_limits','wallet_too_low','invalid_investment_consent','consent_confirmation_required'];

function fail(e:unknown):never{
 const {code,message}=e as {code?:string;message?:string};
 if(code==='42501')throw new ApiError(403,['independent_approval_required','owner_approval_required'].includes(message??'')?message!:'forbidden');
 if(code==='P0002')throw new ApiError(404,'not_found');
 if(code==='55000')throw new ApiError(503,'financial_execution_disabled');
 if(code==='22023')throw new ApiError(400,'invalid_request');
 if(code==='23514'&&blocked.includes(message??''))throw new ApiError(422,message!);
 if(['40001','40P01','55P03'].includes(code??''))throw new ApiError(409,'stale_version');
 throw e;
}

interface Consent{partyId:string;filename:string;mimeType:string;base64:string}
interface Entry{partyId:string;listingId:string;listingVersionId:string;amountCents:string;consentSignedOn:string;consentDocumentVersionId:string}
interface Decision{version:number;action:string;reason?:string;consentConfirmed?:boolean}

export function registerStaffInvestments(app:FastifyInstance,pool:Pool,verify:Verify,store:EvidenceStore|undefined=evidenceStore()){
 const base='/api/v1/staff/investments';
 const call=async(sql:string,values:unknown[])=>{try{return (await pool.query(sql,values)).rows[0].result}catch(e){fail(e)}};
 const write=(sql:string,values:unknown[],check:(result:unknown)=>unknown)=>tx(pool,async c=>{try{return check((await c.query(sql,values)).rows[0].result) as {replayed?:boolean}}catch(e){fail(e)}});
 const receiptOf=(id?:string)=>(result:unknown)=>validateBankingReceipt(result,['pending','approved','rejected'],id);
 const finance=async(req:Parameters<typeof actor>[0])=>{const a=await actor(req,pool,verify);staff(a,'treasury.manage');return a};
 const text=(max:number)=>({type:'string',minLength:1,maxLength:max,pattern:'\\S'});

 app.get<{Querystring:{investor?:string}}>(base+'/options',{schema:{security,response:responses.options,querystring:object({investor:uuid},[])}},async(req,reply)=>{
  const a=await finance(req);reply.header('Cache-Control','no-store');
  return call('SELECT public.staff_investment_options($1,$2) result',[a.id,req.query.investor??null]);
 });

 app.post<{Body:Consent}>(base+'/consent',{bodyLimit:7100000,config:{rateLimit:{max:8,timeWindow:'1 minute'}},schema:{security,response:responses.consent,body:object({partyId:uuid,filename:text(200),mimeType:{type:'string',enum:['application/pdf','image/jpeg','image/png']},base64:{type:'string',minLength:1,maxLength:6990508}})}},async(req,reply)=>{
  const a=await finance(req);reply.header('Cache-Control','no-store');
  if(!store)throw new ApiError(503,'document_storage_unavailable');
  const b=req.body,filename=b.filename.replace(/[\\/\x00-\x1f]/g,'_');
  validateBankingInput([filename]);
  // Nothing is stored for an investor who cannot invest, or while the switch is off.
  const options=await call('SELECT public.staff_investment_options($1,$2) result',[a.id,b.partyId]);
  if(!options.enabled)throw new ApiError(503,'financial_execution_disabled');
  if(options.investor.blockedReason)throw new ApiError(422,options.investor.blockedReason);
  const data=decodeEvidence(b.base64,b.mimeType);
  const saved=await store.save(data,b.mimeType);
  return reply.code(201).send(await write('SELECT public.staff_investment_upload_consent($1,$2,$3,$4,$5,$6,$7,$8) result',[a.id,b.partyId,filename,b.mimeType,data.length,saved.sha256,saved.storageKey,saved.keyId],validateProofReceipt));
 });

 app.post<{Body:Entry}>(base,{schema:{security,response:responses.record,body:object({partyId:uuid,listingId:uuid,listingVersionId:uuid,amountCents:{type:'string',pattern:'^[1-9][0-9]{0,9}$'},consentSignedOn:{type:'string',format:'date'},consentDocumentVersionId:uuid})}},async(req,reply)=>{
  const a=await finance(req);reply.header('Cache-Control','no-store');
  const key=req.headers['idempotency-key'];
  if(typeof key!=='string'||!/^[A-Za-z0-9_.:-]{1,100}$/.test(key))throw new ApiError(400,'idempotency_key_required');
  const b=req.body;
  validateBankingInput([],b.consentSignedOn);
  const result=await write('SELECT public.staff_investment_record($1,$2,$3,$4,$5,$6,$7,$8,$9) result',[a.id,b.partyId,b.listingId,b.listingVersionId,b.amountCents,b.consentSignedOn,b.consentDocumentVersionId,key,req.id],receiptOf());
  return reply.code(result.replayed?200:201).send(result);
 });

 app.get<{Querystring:{status?:string;after?:string}}>(base,{schema:{security,response:responses.list,querystring:object({status,after:uuid},[])}},async(req,reply)=>{
  const a=await finance(req);reply.header('Cache-Control','no-store');
  return call('SELECT public.staff_investment_list($1,$2,$3) result',[a.id,req.query.status??'pending',req.query.after??null]);
 });

 app.get<{Params:{id:string}}>(base+'/:id',{schema:{security,params,response:responses.detail}},async(req,reply)=>{
  const a=await finance(req);reply.header('Cache-Control','no-store');
  return call('SELECT public.staff_investment_detail($1,$2) result',[a.id,req.params.id]);
 });

 app.get<{Params:{id:string}}>(base+'/:id/consent',{schema:{security,params,response:responses.download}},async(req,reply)=>{
  const a=await finance(req);reply.header('Cache-Control','no-store');
  return sendEvidence(reply,store,await call('SELECT public.staff_investment_consent($1,$2,$3) result',[a.id,req.params.id,req.id]),'investment-consent');
 });

 app.post<{Params:{id:string};Body:Decision}>(base+'/:id/decision',{schema:{security,params,response:responses.decision,body:object({version,action:{type:'string',enum:['approve','reject']},reason:{type:'string',maxLength:1000},consentConfirmed:boolean},['version','action'])}},async(req,reply)=>{
  const a=await finance(req);reply.header('Cache-Control','no-store');
  validateBankingInput([req.body.reason],undefined,req.body.version);
  return write('SELECT public.staff_investment_decide($1,$2,$3,$4,$5,$6,$7) result',[a.id,req.params.id,req.body.version,req.body.action,req.body.reason??null,req.body.consentConfirmed===true,req.id],receiptOf(req.params.id));
 });
}
