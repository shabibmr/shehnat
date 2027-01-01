import {adminListingResponses} from './admin-read-contracts.js';
import {adminReviewResponses} from './admin-read-contracts.js';
import {adminDomainResponses} from './admin-read-contracts.js';
import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,staff,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
import {staffApplicationReview} from './staff-review.js';
import {decryptSnapshot,evidenceStore,type EvidenceStore} from './kyc-evidence.js';
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const security=[{bearerAuth:[]}],params={type:'object',required:['id'],properties:{id:uuid}};
const schema=(properties:Record<string,unknown>,required:string[])=>({type:'object',additionalProperties:false,properties,required});
const version={type:'integer',minimum:1};
// A valid encrypted envelope must also contain a review object. Normalize
// authenticated-decryption/JSON failures without exposing submitted values.
export function decryptReviewSnapshot(bytes:Buffer,keyId:string,hash:string):Record<string,unknown>{
 try{
  const value=decryptSnapshot(bytes,keyId,hash);
  if(!value||typeof value!=='object'||Array.isArray(value))throw new ApiError(503,'kyc_snapshot_corrupt');
  return value as Record<string,unknown>;
 }catch(e){if(e instanceof ApiError)throw e;throw new ApiError(503,'kyc_snapshot_corrupt')}
}
export function kycDecisionSnapshot(bytes:Buffer,keyId:string,hash:string){
 const value=decryptReviewSnapshot(bytes,keyId,hash);
 const {dateOfBirth,nationalityId,residenceId}=value;
 if(typeof dateOfBirth!=='string'||!/^\d{4}-\d{2}-\d{2}$/.test(dateOfBirth)||typeof nationalityId!=='string'||!new RegExp(uuid.pattern).test(nationalityId)||typeof residenceId!=='string'||!new RegExp(uuid.pattern).test(residenceId))throw new ApiError(503,'kyc_snapshot_corrupt');
 const dob=new Date(dateOfBirth+'T00:00:00Z');
 if(!Number.isFinite(dob.getTime())||dob.toISOString().slice(0,10)!==dateOfBirth)throw new ApiError(503,'kyc_snapshot_corrupt');
 return {dateOfBirth,nationalityId,residenceId};
}
function renewalProfile(bytes:Buffer,keyId:string,hash:string){
 const {firstName,lastName,occupation,sourceOfFunds,mobile,address}=decryptReviewSnapshot(bytes,keyId,hash);
 return {firstName,lastName,occupation,sourceOfFunds,mobile,address};
}
export function registerKycAdmin(app:FastifyInstance,pool:Pool,verify:Verify,store:EvidenceStore|undefined=evidenceStore()){
 app.get<{Params:{id:string};Querystring:{before?:string}}>('/api/v1/staff/approvals/:id/history',{schema:{security,response:adminDomainResponses.history,params,querystring:schema({before:uuid},[])}},async(req,reply)=>{
 const a=await actor(req,pool,verify);staff(a,'application.review');reply.header('Cache-Control','no-store');
 try{return (await pool.query('SELECT public.staff_approval_history($1,$2,$3) result',[a.id,req.params.id,req.query.before??null])).rows[0].result}catch(e){const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'forbidden');if(code==='P0002')throw new ApiError(404,'not_found');if(code==='22023')throw new ApiError(400,'invalid_history_cursor');throw e}
 });
 app.get<{Params:{id:string}}>('/api/v1/staff/kyc/:id',{schema:{security,response:adminReviewResponses.kycDetail,params}},async(req,reply)=>{
 const a=await actor(req,pool,verify);staff(a,'application.review');reply.header('Cache-Control','no-store');
 return tx(pool,async c=>{const x=await staffApplicationReview(c,a.id,req.params.id,'identity_kyc','detail');const data=decryptReviewSnapshot(x.submitted_data_encrypted,x.encryption_key_id,x.content_hash.trim());
 return {applicationId:x.application_id,applicationType:x.application_type??'identity_kyc',previousExpiryDate:x.previous_expiry_date??null,revision:x.revision,version:x.version,displayName:x.display_name,submission:data,documents:x.documents,checks:x.checks};
 });
 });
 app.get<{Params:{id:string;documentId:string}}>('/api/v1/staff/kyc/:id/documents/:documentId',{schema:{security,response:adminListingResponses.binary,params:{type:'object',required:['id','documentId'],properties:{id:uuid,documentId:uuid}}}},async(req,reply)=>{
 const a=await actor(req,pool,verify);staff(a,'application.review');if(!store?.read)throw new ApiError(503,'document_storage_unavailable');
 const data=await tx(pool,async c=>{const v=await staffApplicationReview(c,a.id,req.params.id,'identity_kyc','download',req.params.documentId,req.id);
 const bytes=await store.read!(v.storage_key,v.encryption_key_id,v.sha256.trim());
 return {bytes,mime:v.mime_type};});
 return reply.header('Cache-Control','no-store').header('Content-Disposition','attachment; filename="kyc-evidence"').header('X-Content-Type-Options','nosniff').type(data.mime).send(data.bytes);
 });
 app.post<{Params:{id:string};Body:{version:number;checkType:string;result:string;notes?:string;lookupReference?:string}}>('/api/v1/staff/kyc/:id/checks',{schema:{security,response:adminDomainResponses.kycCheck,params,body:schema({version,checkType:{type:'string',enum:['identity','address','sanctions']},result:{type:'string',enum:['pass','fail','review']},notes:{type:'string',minLength:1,maxLength:1000},lookupReference:{type:'string',minLength:1,maxLength:200}},['version','checkType','result'])}},async(req,reply)=>{
 const a=await actor(req,pool,verify);staff(a,'application.approve');const b=req.body;
 reply.header('Cache-Control','no-store');
 const notes=b.notes?.trim()||null,lookupReference=b.lookupReference?.trim()||null;
 if(b.checkType==='sanctions'&&!lookupReference)throw new ApiError(400,'sanctions_lookup_reference_required');
 if(b.checkType!=='sanctions'&&(!notes||b.lookupReference!==undefined))throw new ApiError(400,'invalid_check');
 return tx(pool,async c=>{
 try{return (await c.query('SELECT public.kyc_record_check($1,$2,$3,$4,$5,$6,$7) result',[a.id,req.params.id,b.version,b.checkType,b.result,notes,lookupReference])).rows[0].result}
 catch(e){const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'assigned_reviewer_required');if(code==='40001')throw new ApiError(409,'stale_version');if(code==='P0002')throw new ApiError(404,'not_found');if(code==='22023')throw new ApiError(400,'invalid_check');throw e}

 });
 });
 app.post<{Params:{id:string};Body:{version:number;action:string;reason?:string}}>('/api/v1/staff/kyc/:id/decision',{schema:{security,response:adminDomainResponses.kycDecision,params,body:schema({version,action:{type:'string',enum:['approve','reject','return']},reason:{type:'string',minLength:1,maxLength:1000}},['version','action'])}},async(req,reply)=>{
 const a=await actor(req,pool,verify);staff(a,'application.approve');const b=req.body;
 reply.header('Cache-Control','no-store');
 if(b.action!=='approve'&&!b.reason?.trim())throw new ApiError(400,'reason_required');
 return tx(pool,async c=>{
 const x=await staffApplicationReview(c,a.id,req.params.id,'identity_kyc','decision');
 if(x.version!==b.version)throw new ApiError(409,'stale_version');
 if(a.id===x.submitted_by||a.id===x.requested_by)throw new ApiError(403,'maker_checker');
 const snapshot=b.action==='approve'?kycDecisionSnapshot(x.submitted_data_encrypted,x.encryption_key_id,x.content_hash.trim()):null;
 const decision=[a.id,req.params.id,b.version,b.action,b.reason??null,snapshot?.dateOfBirth??null,snapshot?.nationalityId??null,snapshot?.residenceId??null];
 // A renewal applies the submitted profile only once approved; a first identity
 // check stored it at submission.
 const profile=x.application_type==='kyc_renewal'&&b.action==='approve'?renewalProfile(x.submitted_data_encrypted,x.encryption_key_id,x.content_hash.trim()):null;
 try{return (x.application_type==='kyc_renewal'
  ?await c.query('SELECT public.kyc_decide_renewal($1,$2,$3,$4,$5,$6,$7,$8,$9::jsonb) result',[...decision,JSON.stringify(profile)])
  :await c.query('SELECT public.kyc_decide_identity($1,$2,$3,$4,$5,$6,$7,$8) result',decision)).rows[0].result}
 catch(e){const err=e as {code?:string;message?:string};if(err.code==='42501')throw new ApiError(403,'assigned_reviewer_required');if(err.code==='40001'||err.code==='P0001')throw new ApiError(409,'decision_rejected');if(err.code==='P0002')throw new ApiError(404,'not_found');if(err.code==='22023')throw new ApiError(400,'invalid_decision');if(err.code==='23514')throw new ApiError(422,['kyc_eligibility_failed','compliance_checks_required','required_evidence_missing','id_expired','identity_mismatch'].includes(err.message??'')?err.message!:'decision_rejected');throw e}

 });
 });
}
