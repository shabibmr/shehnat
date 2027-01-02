import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,staff,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
import {encryptSnapshot,evidenceStore,type EvidenceStore} from './kyc-evidence.js';
import {evidenceFilename,saveEvidence,uploadProjection,type Upload} from './kyc-routes.js';
import {decryptReviewSnapshot} from './kyc-admin.js';
import {apiErrorResponse} from './admin-read-contracts.js';
const string={type:'string'},text={type:'string',nullable:true},bool={type:'boolean'},version={type:'integer',minimum:1};
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const str=(maxLength:number)=>({type:'string',minLength:1,maxLength});
const object=(properties:Record<string,unknown>,required=Object.keys(properties))=>({type:'object',properties,required,additionalProperties:false});
const response=(status:number,properties:Record<string,unknown>)=>({[status]:object(properties),...Object.fromEntries([400,401,403,404,409,422,500,503].map(s=>[s,apiErrorResponse]))});
const security=[{bearerAuth:[]}],params=object({id:uuid});
const documentType={type:'string',enum:['trading_profile','trade_licence','broker_agreement']},traderType={type:'string',enum:['business','individual']};
const open={type:'string',enum:['draft','returned']};
const list=response(200,{items:{type:'array',items:object({id:uuid,partyId:uuid,partyNumber:string,displayName:string,email:string,signedIn:bool,kycStatus:string,status:open,startedAt:string})},hasMore:bool,nextCursor:{...uuid,nullable:true}});
const detail=response(200,{partyId:uuid,displayName:string,email:string,signedIn:bool,kycStatus:string,status:string,version,decisionReason:text,
 documents:{type:'array',items:object({documentVersionId:uuid,documentType,filename:string,uploadedAt:string})},
 // What was sent last time, while a returned registration is being corrected.
 submitted:{...object({traderType:{...traderType,nullable:true},tradingName:string,registrationCountryId:uuid,registrationNumber:text,activities:string,yearsOfExperience:{type:'integer'},previousShipmentCount:{type:'integer'}}),nullable:true}});
const submission=object({version,traderType,tradingName:str(200),registrationCountryId:uuid,registrationNumber:str(100),activities:str(1500),yearsOfExperience:{type:'integer',minimum:0,maximum:100},previousShipmentCount:{type:'integer',minimum:0,maximum:100000},
 documentVersionId:uuid,licenceVersionId:uuid,agreementVersionId:uuid,acknowledged:{type:'boolean',const:true}},
 ['version','traderType','tradingName','registrationCountryId','activities','yearsOfExperience','previousShipmentCount','documentVersionId','agreementVersionId','acknowledged']);
interface Submission{version:number;traderType:'business'|'individual';tradingName:string;registrationCountryId:string;registrationNumber?:string;activities:string;yearsOfExperience:number;previousShipmentCount:number;documentVersionId:string;licenceVersionId?:string;agreementVersionId:string;acknowledged:boolean}
function mapError(e:unknown):never{
 const {code,message=''}=e as {code?:string;message?:string};
 if(code==='42501')throw new ApiError(403,'forbidden');if(code==='P0002')throw new ApiError(404,'not_found');if(code==='22023')throw new ApiError(400,'invalid_request');
 if(code==='23505')throw new ApiError(409,message==='registration_exists'?'registration_exists':'email_in_use');if(code==='40001')throw new ApiError(409,'stale_version');
 if(code==='23514'&&['manager_not_eligible','country_restricted','broker_documents_required','registration_closed'].includes(message))throw new ApiError(422,message);
 if(code==='P0001'&&message==='manager_workflow_unavailable')throw new ApiError(503,message);throw e;
}
// Staff create a Deal Broker and submit the trading registration with the
// agreement the broker signed. KYC stays with /staff/investors/:id/kyc-*.
export function registerAdminBrokerRegistrations(app:FastifyInstance,pool:Pool,verify:Verify,store:EvidenceStore|undefined=evidenceStore()){
 const run=async(req:Parameters<typeof actor>[0],reply:{header(name:string,value:string):unknown},sql:string,values:(actorId:string)=>unknown[])=>{
  const a=await actor(req,pool,verify);staff(a,'application.review');reply.header('Cache-Control','no-store');
  try{return await tx(pool,async c=>(await c.query(sql,values(a.id))).rows[0].result);}catch(e){return mapError(e);}
 };
 const root='/api/v1/staff/broker-registrations';
 app.get<{Querystring:{cursor?:string;limit?:string}}>(root,{schema:{security,response:list,querystring:object({cursor:uuid,limit:{type:'string',pattern:'^(?:[1-9]|[1-9][0-9]|100)$'}},[])}},async(req,reply)=>
  run(req,reply,'SELECT public.staff_broker_registrations($1,$2,$3) result',id=>[id,req.query.cursor??null,Number(req.query.limit??50)]));
 // The account has no login until its owner signs in with this verified email (auth/register links it).
 app.post<{Body:{email:string;firstName:string;displayName:string}}>(root,{schema:{security,response:response(201,{partyId:uuid}),body:object({email:{type:'string',minLength:3,maxLength:254},firstName:str(100),displayName:str(200)})}},async(req,reply)=>{
  const b=req.body,result=await run(req,reply,'SELECT public.staff_create_broker($1,$2,$3,$4) result',id=>[id,b.email,b.firstName,b.displayName]);return reply.code(201).send(result);
 });
 // For someone who already has an account.
 app.post<{Params:{id:string}}>(root+'/:id',{schema:{security,response:response(201,{partyId:uuid}),params}},async(req,reply)=>{
  const result=await run(req,reply,'SELECT public.staff_start_broker_registration($1,$2) result',id=>[id,req.params.id]);return reply.code(201).send(result);
 });
 app.get<{Params:{id:string}}>(root+'/:id',{schema:{security,response:detail,params}},async(req,reply)=>{
  const {submitted,...rest}=await run(req,reply,'SELECT public.staff_read_broker_registration($1,$2) result',id=>[id,req.params.id]);
  if(!submitted)return {...rest,submitted:null};
  const p=decryptReviewSnapshot(Buffer.from(submitted.data,'hex'),submitted.keyId,submitted.hash.trim());
  return {...rest,submitted:{traderType:p.traderType??null,tradingName:p.tradingName,registrationCountryId:p.registrationCountryId,registrationNumber:p.registrationNumber??null,activities:p.activities,yearsOfExperience:p.yearsOfExperience,previousShipmentCount:p.previousShipmentCount}};
 });
 app.post<{Params:{id:string};Body:Upload}>(root+'/:id/documents',{bodyLimit:7100000,config:{rateLimit:{max:8,timeWindow:'1 minute'}},schema:{security,response:response(201,{documentId:uuid,documentVersionId:uuid,scanStatus:string}),params,
  body:object({documentType,mimeType:{type:'string',enum:['application/pdf','image/jpeg','image/png']},filename:str(200),base64:str(6990508)})}},async(req,reply)=>{
  const a=await actor(req,pool,verify);staff(a,'application.review');reply.header('Cache-Control','no-store');const b=req.body;
  const {data,saved}=await saveEvidence(store,b);
  try{const result=await tx(pool,async c=>uploadProjection(await c.query('SELECT public.staff_upload_broker_document($1,$2,$3,$4,$5,$6,$7,$8,$9) result',[a.id,req.params.id,b.documentType,evidenceFilename(b.filename),b.mimeType,data.length,saved.sha256,saved.storageKey,saved.keyId])));return reply.code(201).send(result);}catch(e){return mapError(e);}
 });
 app.post<{Params:{id:string};Body:Submission}>(root+'/:id/submission',{schema:{security,response:response(200,{approvalRequestId:uuid,status:string}),params,body:submission}},async(req,reply)=>{
  const b=req.body;
  // A business is its registration number and trade licence; an individual trader has no licence.
  if(!b.tradingName.trim()||!b.activities.trim()||(b.traderType==='business'?!b.registrationNumber?.trim()||!b.licenceVersionId:b.licenceVersionId!==undefined))throw new ApiError(400,'invalid_submission');
  return run(req,reply,'SELECT public.staff_submit_broker_registration($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11) result',id=>{const s=encryptSnapshot(b);return [id,req.params.id,b.version,b.traderType,b.registrationCountryId,b.documentVersionId,b.licenceVersionId??null,b.agreementVersionId,s.bytes,s.keyId,s.hash];});
 });
}
