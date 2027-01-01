import {adminListingResponses} from './admin-read-contracts.js';
import {adminReviewResponses} from './admin-read-contracts.js';
import {adminDomainResponses} from './admin-read-contracts.js';
import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,customer,permission,staff,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
import {staffApplicationReview} from './staff-review.js';
import {encryptSnapshot,evidenceStore} from './kyc-evidence.js';
import {decryptReviewSnapshot} from './kyc-admin.js';
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const version={type:'integer',minimum:1};
const str=(max:number)=>({type:'string',minLength:1,maxLength:max});
const security=[{bearerAuth:[]}],params={type:'object',required:['id'],properties:{id:uuid}};
const body=(properties:Record<string,unknown>,required:string[])=>({type:'object',additionalProperties:false,properties,required});
interface Profile {version:number;tradingName:string;registrationCountryId:string;registrationNumber?:string;activities:string;yearsOfExperience:number;previousShipmentCount:number;documentVersionId:string;acknowledged:boolean}
export function registerManager(app:FastifyInstance,pool:Pool,verify:Verify){
 const store=evidenceStore();
 app.patch<{Body:{version:number;exposureLimitCents:string;reason:string}}>('/api/v1/staff/settings/manager-default-exposure',{schema:{security,response:adminDomainResponses.managerExposure,body:body({version,exposureLimitCents:{type:'string',pattern:'^[0-9]{1,18}$'},reason:str(1000)},['version','exposureLimitCents','reason'])}},async req=>{
 const a=await actor(req,pool,verify);staff(a,'settings.manage');const b=req.body;
 return tx(pool,async c=>{try{return (await c.query('SELECT public.owner_set_manager_exposure($1,$2,$3,$4) result',[a.id,b.version,b.exposureLimitCents,b.reason])).rows[0].result}catch(e){const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'forbidden');if(code==='40001')throw new ApiError(409,'stale_version');if(code==='22023')throw new ApiError(400,'invalid_request');throw e}});
 });

 app.get('/api/v1/me/manager-profile',{schema:{security}},async(req,reply)=>{
 const a=await actor(req,pool,verify);const p=customer(a);reply.header('Cache-Control','no-store');
 return {profile:(await pool.query('SELECT trading_name,registration_country_id,registration_number,trading_activities,years_of_experience,previous_shipment_count,exposure_limit,approved_at,version FROM manager_profiles WHERE party_id=$1',[p])).rows[0]??null,role:(await pool.query("SELECT status FROM party_roles WHERE party_id=$1 AND role_code='manager'",[p])).rows[0]?.status??null};
 });
 app.post<{Params:{id:string};Body:Profile}>('/api/v1/me/manager-applications/:id/submit',{schema:{security,params,body:body({version,tradingName:str(200),registrationCountryId:uuid,registrationNumber:str(100),activities:str(1500),yearsOfExperience:{type:'integer',minimum:0,maximum:100},previousShipmentCount:{type:'integer',minimum:0,maximum:100000},documentVersionId:uuid,acknowledged:{type:'boolean',const:true}},['version','tradingName','registrationCountryId','activities','yearsOfExperience','previousShipmentCount','documentVersionId','acknowledged'])}},async req=>{
 const a=await actor(req,pool,verify);permission(a,'application.submit');customer(a);const b=req.body,enc=encryptSnapshot(b);
 return tx(pool,async c=>{
 try{return (await c.query('SELECT public.manager_submit_registration($1,$2,$3,$4,$5,$6,$7,$8,$9) result',[a.id,req.params.id,b.version,b.registrationCountryId,b.documentVersionId,b.acknowledged,enc.bytes,enc.keyId,enc.hash])).rows[0].result}
 catch(e){const err=e as {code?:string;message?:string};if(err.code==='42501')throw new ApiError(403,'forbidden');if(err.code==='P0002')throw new ApiError(404,'not_found');if(err.code==='40001'||err.code==='23505')throw new ApiError(409,'invalid_application_state');if(err.code==='22023')throw new ApiError(400,'invalid_submission');if(err.code==='P0001'&&err.message==='manager_workflow_unavailable')throw new ApiError(503,'manager_workflow_unavailable');if(err.code==='23514')throw new ApiError(422,['manager_not_eligible','country_restricted','trading_evidence_required'].includes(err.message??'')?err.message!:'invalid_submission');throw e}
 });
 });

 app.get<{Params:{id:string}}>('/api/v1/staff/manager-applications/:id',{schema:{security,response:adminReviewResponses.managerDetail,params}},async(req,reply)=>{
 const a=await actor(req,pool,verify);staff(a,'application.review');reply.header('Cache-Control','no-store');
 return tx(pool,async c=>{const x=await staffApplicationReview(c,a.id,req.params.id,'manager_registration','detail');const profile=decryptReviewSnapshot(x.submitted_data_encrypted,x.encryption_key_id,x.content_hash.trim());const exposure=(await c.query('SELECT public.staff_manager_exposure($1,$2) result',[a.id,req.params.id])).rows[0].result;return {applicationId:x.application_id,version:x.version,profile,documents:x.documents,...exposure};});
 });
 app.get<{Params:{id:string;documentId:string}}>('/api/v1/staff/manager-applications/:id/documents/:documentId',{schema:{security,response:adminListingResponses.binary,params:{type:'object',required:['id','documentId'],properties:{id:uuid,documentId:uuid}}}},async(req,reply)=>{
 const a=await actor(req,pool,verify);staff(a,'application.review');if(!store?.read)throw new ApiError(503,'document_storage_unavailable');
 const data=await tx(pool,async c=>{const v=await staffApplicationReview(c,a.id,req.params.id,'manager_registration','download',req.params.documentId,req.id);const bytes=await store.read!(v.storage_key,v.encryption_key_id,v.sha256.trim());return {bytes,mime:v.mime_type};});
 return reply.header('Cache-Control','no-store').header('Content-Disposition','attachment; filename="trading-evidence"').header('X-Content-Type-Options','nosniff').type(data.mime).send(data.bytes);
 });
 app.post<{Params:{id:string};Body:{version:number;action:string;reason?:string;exposureLimitCents?:string;tradingVerified?:boolean}}>('/api/v1/staff/manager-applications/:id/decision',{schema:{security,response:adminDomainResponses.managerDecision,params,body:body({version,action:{type:'string',enum:['approve','reject','return']},reason:str(1000),exposureLimitCents:{type:'string',pattern:'^[0-9]{1,18}$'},tradingVerified:{type:'boolean'}},['version','action'])}},async req=>{
 const a=await actor(req,pool,verify);staff(a,'application.approve');const b=req.body;if(b.action!=='approve'&&!b.reason?.trim())throw new ApiError(400,'reason_required');
 return tx(pool,async c=>{const x=await staffApplicationReview(c,a.id,req.params.id,'manager_registration','decision');if(x.version!==b.version)throw new ApiError(409,'stale_version');if(a.id===x.submitted_by||a.id===x.requested_by)throw new ApiError(403,'maker_checker');
 // Rejecting or returning needs no profile, so an unreadable snapshot cannot strand the application.
 const p=b.action==='approve'?decryptReviewSnapshot(x.submitted_data_encrypted,x.encryption_key_id,x.content_hash.trim()):null;
 try{const result=(await c.query('SELECT public.manager_decide_registration($1,$2,$3,$4,$5,$6::jsonb,$7,$8) result',[a.id,req.params.id,b.version,b.action,b.reason??null,JSON.stringify(p),b.exposureLimitCents??null,b.tradingVerified??false])).rows[0].result;
 if(result?.status!=='approved')return result;
 // Lets the owner open the new broker profile; null for other reviewers.
 const partyId=(await c.query('SELECT public.staff_registration_broker($1,$2) id',[a.id,req.params.id])).rows[0]?.id;
 return partyId?{...result,partyId}:result}
 catch(e){const err=e as {code?:string;message?:string};if(err.code==='42501')throw new ApiError(403,err.message==='owner_exposure_override_required'?'owner_exposure_override_required':'assigned_reviewer_required');if(err.code==='40001'||err.code==='P0001'||err.code==='23505')throw new ApiError(409,'decision_rejected');if(err.code==='P0002')throw new ApiError(404,'not_found');if(err.code==='22023')throw new ApiError(400,err.message==='exposure_override_reason_required'?'exposure_override_reason_required':'invalid_decision');if(err.code==='23514')throw new ApiError(422,['trading_verification_required','default_exposure_unconfigured','invalid_default_exposure','invalid_exposure_limit','manager_not_eligible','trading_evidence_required','invalid_manager_profile'].includes(err.message??'')?err.message!:'decision_rejected');throw e}

 });
 });
}
