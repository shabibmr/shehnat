import {createHash} from 'node:crypto';
import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,customer,permission,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
import {decodeEvidence,encryptSnapshot,evidenceStore,type EvidenceStore} from './kyc-evidence.js';
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const str=(max:number)=>({type:'string',minLength:1,maxLength:max});
const body=(properties:Record<string,unknown>,required:string[])=>({type:'object',additionalProperties:false,properties,required});
const security=[{bearerAuth:[]}];
const params={type:'object',required:['id'],properties:{id:uuid}};
// Keep the existing seven-field SQL contract; never disclose unrecognized fields.
function ownApplicationProjection(r:{rowCount:number|null;rows:{result:unknown}[]},expected:string){
 const invalid=()=>{throw new ApiError(503,'kyc_projection_unavailable')};
 if(r.rowCount!==1||r.rows.length!==1)return invalid();
 const value=r.rows[0].result;
 if(!value||typeof value!=='object'||Array.isArray(value))return invalid();
 const {id,status,version,revision,decisionReason,submittedAt,approvalStatus}=value as Record<string,unknown>;
 const nullableText=(v:unknown)=>v===null||typeof v==='string';
 if(typeof id!=='string'||id.toLowerCase()!==expected.toLowerCase()||typeof status!=='string'||!status||typeof version!=='number'||!Number.isSafeInteger(version)||version<1||typeof revision!=='number'||!Number.isSafeInteger(revision)||revision<0||!nullableText(decisionReason)||!nullableText(submittedAt)||!nullableText(approvalStatus))return invalid();
 return {id,status,version,revision,decisionReason,submittedAt,approvalStatus};
}
const projectionError=()=>{throw new ApiError(503,'kyc_projection_unavailable')};
function projectionObject(value:unknown):Record<string,unknown>{
 if(!value||typeof value!=='object'||Array.isArray(value))return projectionError();
 return value as Record<string,unknown>;
}
function projectionRow(r:{rowCount:number|null;rows:{result:unknown}[]}){
 if(r.rowCount!==1||r.rows.length!==1)return projectionError();
 return projectionObject(r.rows[0].result);
}
const projectionUuid=(v:unknown):v is string=>typeof v==='string'&&new RegExp(uuid.pattern).test(v);
const projectionInteger=(v:unknown):v is number=>typeof v==='number'&&Number.isSafeInteger(v)&&v>=1&&v<=2147483647;
const projectionNullableText=(v:unknown)=>v===null||typeof v==='string';
export function uploadProjection(r:Parameters<typeof projectionRow>[0]){
 const {documentId,documentVersionId,scanStatus}=projectionRow(r);
 if(!projectionUuid(documentId)||!projectionUuid(documentVersionId)||scanStatus!=='clean')return projectionError();
 return {documentId,documentVersionId,scanStatus};
}
function submissionProjection(r:Parameters<typeof projectionRow>[0],expected:string,prior:number){
 const {applicationId,revision,status,approvalRequestId,version}=projectionRow(r);
 if(!projectionUuid(applicationId)||applicationId.toLowerCase()!==expected.toLowerCase()||!projectionInteger(revision)||status!=='submitted'||!projectionUuid(approvalRequestId)||!projectionInteger(version)||version!==prior+1)return projectionError();
 return {applicationId,revision,status,approvalRequestId,version};
}
function evidenceProjection(r:Parameters<typeof projectionRow>[0]){
 const {items}=projectionRow(r);
 if(!Array.isArray(items)||items.length>100)return projectionError();
 const seen=new Set<string>();
 return {items:items.map(raw=>{
  const {documentVersionId,documentType,filename,scanStatus}=projectionObject(raw);
  if(!projectionUuid(documentVersionId)||seen.has(documentVersionId.toLowerCase())||(documentType!=='photo_id'&&documentType!=='proof_of_address')||typeof filename!=='string'||!filename||filename.length>200||scanStatus!=='clean')return projectionError();
  seen.add(documentVersionId.toLowerCase());return {documentVersionId,documentType,filename,scanStatus};
 })};
}
// Bounded own evidence history (migration 213). Keyset continuation must be
// the last returned id and present exactly when more rows exist.
function evidencePageProjection(r:Parameters<typeof projectionRow>[0],limit:number,cursor:string|null){
 const {hasMore,nextCursor}=projectionRow(r);
 const {items}=evidenceProjection(r);
 if(typeof hasMore!=='boolean'||items.length>limit)return projectionError();
 // Every returned version must also be strictly below the requested cursor.
 // Descending intra-page order alone cannot prevent a repeated/newer page.
 if(cursor!==null&&items.some(item=>item.documentVersionId.toLowerCase()>=cursor.toLowerCase()))return projectionError();
 if(hasMore){
  if(items.length!==limit||!projectionUuid(nextCursor)||nextCursor.toLowerCase()!==items[items.length-1].documentVersionId.toLowerCase())return projectionError();
 }else if(nextCursor!==null)return projectionError();
 for(let n=1;n<items.length;n++)if(items[n-1].documentVersionId.toLowerCase()<=items[n].documentVersionId.toLowerCase())return projectionError();
 return {items,hasMore,nextCursor};
}
function profileProjection(r:Parameters<typeof projectionRow>[0]){
 const {firstName,lastName,displayName,dateOfBirth,nationalityId,residenceId,occupation,sourceOfFunds,kycStatus,version,address,mobile}=projectionRow(r);
 if(![firstName,lastName,displayName,dateOfBirth,occupation,sourceOfFunds].every(projectionNullableText)||!(nationalityId===null||projectionUuid(nationalityId))||!(residenceId===null||projectionUuid(residenceId))||typeof kycStatus!=='string'||!kycStatus||!projectionInteger(version))return projectionError();
 let safeAddress=null,safeMobile=null;
 if(address!==null){
  const {line1,line2,city,region,postalCode,countryId}=projectionObject(address);
  if(typeof line1!=='string'||typeof city!=='string'||![line2,region,postalCode].every(projectionNullableText)||!projectionUuid(countryId))return projectionError();
  safeAddress={line1,line2,city,region,postalCode,countryId};
 }
 if(mobile!==null){
  const {value,verified}=projectionObject(mobile);
  if(typeof value!=='string'||typeof verified!=='boolean')return projectionError();
  safeMobile={value,verified};
 }
 return {firstName,lastName,displayName,dateOfBirth,nationalityId,residenceId,occupation,sourceOfFunds,kycStatus,version,address:safeAddress,mobile:safeMobile};
}
export interface Upload{documentType:string;mimeType:string;filename:string;base64:string}
export const evidenceFilename=(name:string)=>name.replace(/[\\/\x00-\x1f]/g,'_');
export async function saveEvidence(store:EvidenceStore|undefined,file:Upload){
 if(!store)throw new ApiError(503,'document_storage_unavailable');
 const data=decodeEvidence(file.base64,file.mimeType);
 const saved=await store.save(data,file.mimeType);
 // A storage adapter must attest to these exact bytes before the trusted
 // database command can record a clean document version. Do not delete an
 // object on failed metadata validation; controlled reconciliation owns cleanup.
 if(!saved.storageKey?.trim()||!saved.keyId?.trim()||saved.sha256!==createHash('sha256').update(data).digest('hex'))throw new ApiError(503,'document_storage_unavailable');
 return {data,saved};
}
interface Submit{firstName:string;lastName:string;mobile:string;address:{line1:string;line2?:string;city:string;region?:string;postalCode?:string};legalDocumentIds:string[];version:number;dateOfBirth:string;nationalityId:string;residenceId:string;occupation:string;sourceOfFunds:string;idType:string;idNumber:string;idExpiryDate:string;documentVersionIds:string[];acknowledged:boolean}
interface Renewal{idType:string;idNumber:string;idExpiryDate:string;documentVersionIds:string[]}
const nullable={type:['string','null']};
const renewalState=body({idExpiryDate:nullable,canSubmit:{type:'boolean'},status:nullable,decisionReason:nullable,submittedAt:nullable,preparedDocuments:{type:'array',items:body({documentVersionId:uuid,documentType:{type:'string',enum:['photo_id','proof_of_address']},filename:str(200)},['documentVersionId','documentType','filename'])}},['idExpiryDate','canSubmit','status','decisionReason','submittedAt','preparedDocuments']);
const renewalReceipt=body({status:{type:'string',enum:['submitted']},approvalRequestId:uuid},['status','approvalRequestId']);
export function registerKycRoutes(app:FastifyInstance,pool:Pool,verify:Verify,store:EvidenceStore|undefined=evidenceStore()){
 app.get('/api/v1/me/kyc/evidence',{schema:{security}},async(req,reply)=>{
 const a=await actor(req,pool,verify);permission(a,'application.submit');customer(a);reply.header('Cache-Control','no-store');
 try{return evidenceProjection(await pool.query('SELECT public.kyc_recover_own_evidence($1) result',[a.id]))}catch(e){if((e as {code?:string}).code==='42501')throw new ApiError(403,'forbidden');throw e}
 });
 app.get<{Querystring:{limit?:string;cursor?:string}}>('/api/v1/me/kyc/evidence/history',{schema:{security,querystring:{type:'object',additionalProperties:false,properties:{limit:{type:'string',pattern:'^(?:[1-9]|[1-9][0-9]|100)$'},cursor:uuid}}}},async(req,reply)=>{
 const a=await actor(req,pool,verify);permission(a,'application.submit');customer(a);reply.header('Cache-Control','no-store');
 const limit=req.query.limit===undefined?25:Number(req.query.limit);
 try{return evidencePageProjection(await pool.query('SELECT public.kyc_recover_own_evidence_page($1,$2,$3) result',[a.id,req.query.cursor??null,limit]),limit,req.query.cursor??null)}
 catch(e){const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'forbidden');if(code==='22023')throw new ApiError(400,'invalid_pagination');throw e}
 });
 app.get('/api/v1/me/kyc/profile',{schema:{security}},async(req,reply)=>{
 const a=await actor(req,pool,verify);permission(a,'profile.own');customer(a);reply.header('Cache-Control','no-store');
 try{return profileProjection(await pool.query('SELECT public.kyc_read_own_profile($1) result',[a.id]))}catch(e){if((e as {code?:string}).code==='42501')throw new ApiError(403,'forbidden');throw e}
 });
 app.get('/api/v1/me/kyc/legal-documents',{schema:{security}},async(req,reply)=>{
 const a=await actor(req,pool,verify);permission(a,'application.submit');customer(a);reply.header('Cache-Control','no-store');
 try{return (await pool.query('SELECT public.kyc_legal_requirements($1) result',[a.id])).rows[0].result}catch(e){if((e as {code?:string}).code==='42501')throw new ApiError(403,'forbidden');throw e}
 });
 app.get<{Params:{id:string}}>('/api/v1/me/kyc/applications/:id',{schema:{security,params}},async(req,reply)=>{
 const a=await actor(req,pool,verify);permission(a,'application.submit');customer(a);reply.header('Cache-Control','no-store');
 try{return ownApplicationProjection(await pool.query('SELECT public.kyc_read_own_application($1,$2) result',[a.id,req.params.id]),req.params.id)}catch(e){const code=(e as {code?:string}).code;if(code==='P0002')throw new ApiError(404,'not_found');if(code==='42501')throw new ApiError(403,'forbidden');throw e}
 });
 app.post<{Body:Upload}>('/api/v1/me/documents',{bodyLimit:7100000,schema:{security,body:body({documentType:{type:'string',enum:['photo_id','proof_of_address','trading_profile','listing_evidence','expense_evidence','bank_proof']},mimeType:{type:'string',enum:['application/pdf','image/jpeg','image/png']},filename:str(200),base64:str(6990508)},['documentType','mimeType','filename','base64'])},config:{rateLimit:{max:8,timeWindow:'1 minute'}}},async(req,reply)=>{
 const a=await actor(req,pool,verify);permission(a,'application.submit');customer(a);
 reply.header('Cache-Control','no-store');
 const {data,saved}=await saveEvidence(store,req.body);
 try{
 const result=await tx(pool,async c=>{
 try{return uploadProjection(await c.query('SELECT public.kyc_upload_evidence($1,$2,$3,$4,$5,$6,$7,$8) result',[a.id,req.body.documentType,evidenceFilename(req.body.filename),req.body.mimeType,data.length,saved.sha256,saved.storageKey,saved.keyId]))}
 catch(e){const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'forbidden');if(code==='22023')throw new ApiError(400,'invalid_evidence_metadata');throw e}

 });return reply.code(201).send(result);
 }catch(e){/* Orphaned encrypted objects require controlled reconciliation; do not delete on ambiguous commit. */throw e}
 });
 app.get('/api/v1/me/kyc/renewal',{schema:{security,response:{200:renewalState}}},async(req,reply)=>{
 const a=await actor(req,pool,verify);permission(a,'application.submit');customer(a);reply.header('Cache-Control','no-store');
 try{return (await pool.query('SELECT public.kyc_read_own_renewal($1) result',[a.id])).rows[0].result}catch(e){if((e as {code?:string}).code==='42501')throw new ApiError(403,'forbidden');throw e}
 });
 // Only the ID and its proof change. Everything else in the reviewed snapshot is
 // the approved profile, so the investor cannot alter it through a renewal.
 app.post<{Body:Renewal}>('/api/v1/me/kyc/renewal',{schema:{security,response:{200:renewalReceipt},body:body({idType:{type:'string',enum:['passport','national_id','drivers_licence','residence_permit']},idNumber:str(200),idExpiryDate:{type:'string',pattern:'^[0-9]{4}-[0-9]{2}-[0-9]{2}$'},documentVersionIds:{type:'array',items:uuid,minItems:2,maxItems:2,uniqueItems:true}},['idType','idNumber','idExpiryDate','documentVersionIds'])}},async(req,reply)=>{
 const a=await actor(req,pool,verify);permission(a,'application.submit');customer(a);const b=req.body;
 reply.header('Cache-Control','no-store');
 if(!b.idNumber.trim())throw new ApiError(400,'invalid_submission');
 const expiry=new Date(b.idExpiryDate+'T00:00:00Z');if(!Number.isFinite(expiry.getTime())||expiry.toISOString().slice(0,10)!==b.idExpiryDate)throw new ApiError(400,'invalid_id_expiry_date');
 return tx(pool,async c=>{
 try{
 const {kycStatus:_status,version:_version,displayName:_name,mobile,...profile}=profileProjection(await c.query('SELECT public.kyc_read_own_profile($1) result',[a.id]));
 const encrypted=encryptSnapshot({applicationType:'kyc_renewal',...profile,mobile:mobile?.value??null,...b});
 return (await c.query('SELECT public.kyc_submit_renewal($1,$2,$3,$4,$5,$6) result',[a.id,b.documentVersionIds,b.idExpiryDate,encrypted.bytes,encrypted.keyId,encrypted.hash])).rows[0].result;
 }catch(e){const err=e as {code?:string;message?:string};if(err.code==='42501')throw new ApiError(403,'forbidden');if(err.code==='40001')throw new ApiError(409,'invalid_application_state');if(err.code==='23514')throw new ApiError(422,['required_evidence_missing','id_expired','id_expiry_not_later'].includes(err.message??'')?err.message!:'kyc_eligibility_failed');if(err.code==='P0001')throw new ApiError(503,'kyc_workflow_unavailable');if(err.code==='22023')throw new ApiError(400,'invalid_submission');throw e}
 });
 });
 app.post<{Params:{id:string};Body:Submit}>('/api/v1/me/applications/:id/submit',{schema:{security,params,body:body({firstName:str(100),lastName:str(100),mobile:{type:'string',pattern:'^[+][1-9][0-9]{7,14}$'},address:body({line1:str(250),line2:str(250),city:str(100),region:str(100),postalCode:str(20)},['line1','city']),legalDocumentIds:{type:'array',items:uuid,minItems:2,maxItems:2,uniqueItems:true},version:{type:'integer',minimum:1},dateOfBirth:{type:'string',pattern:'^[0-9]{4}-[0-9]{2}-[0-9]{2}$'},nationalityId:uuid,residenceId:uuid,occupation:str(200),sourceOfFunds:str(200),idType:{type:'string',enum:['passport','national_id','drivers_licence','residence_permit']},idNumber:str(200),idExpiryDate:{type:'string',pattern:'^[0-9]{4}-[0-9]{2}-[0-9]{2}$'},documentVersionIds:{type:'array',items:uuid,minItems:2,maxItems:2,uniqueItems:true},acknowledged:{type:'boolean',const:true}},['firstName','lastName','mobile','address','legalDocumentIds','version','dateOfBirth','nationalityId','residenceId','occupation','sourceOfFunds','idType','idNumber','idExpiryDate','documentVersionIds','acknowledged'])}},async(req,reply)=>{
 const a=await actor(req,pool,verify);permission(a,'application.submit');customer(a);const b=req.body;
 reply.header('Cache-Control','no-store');
 if(!b.idNumber.trim())throw new ApiError(400,'invalid_submission');
 const dob=new Date(b.dateOfBirth+'T00:00:00Z');if(!Number.isFinite(dob.getTime())||dob.toISOString().slice(0,10)!==b.dateOfBirth)throw new ApiError(400,'invalid_birth_date');
 const expiry=new Date(b.idExpiryDate+'T00:00:00Z');if(!Number.isFinite(expiry.getTime())||expiry.toISOString().slice(0,10)!==b.idExpiryDate)throw new ApiError(400,'invalid_id_expiry_date');
 const encrypted=encryptSnapshot(b);
 return tx(pool,async c=>{
 try{return submissionProjection(await c.query('SELECT public.kyc_submit_complete($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17::jsonb,$18,$19,$20) result',[a.id,req.params.id,b.version,b.dateOfBirth,b.nationalityId,b.residenceId,b.occupation,b.sourceOfFunds,b.documentVersionIds,b.acknowledged,encrypted.bytes,encrypted.keyId,encrypted.hash,b.firstName,b.lastName,b.mobile,JSON.stringify(b.address),b.legalDocumentIds,req.id,b.idExpiryDate]),req.params.id,b.version)}
 catch(e){const err=e as {code?:string;message?:string};if(err.code==='42501')throw new ApiError(403,'forbidden');if(err.code==='P0002')throw new ApiError(404,'not_found');if(err.code==='40001')throw new ApiError(409,['invalid_party_state','legal_version_changed'].includes(err.message??'')?err.message!:'invalid_application_state');if(err.code==='23514')throw new ApiError(422,['required_evidence_missing','id_expired'].includes(err.message??'')?err.message!:'kyc_eligibility_failed');if(err.code==='P0001')throw new ApiError(503,err.message==='legal_documents_unavailable'?'legal_documents_unavailable':'kyc_workflow_unavailable');if(err.code==='22023')throw new ApiError(400,'invalid_submission');throw e}

 });
 });
}
