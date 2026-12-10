import type {FastifyInstance} from 'fastify';
import type {Pool,PoolClient} from 'pg';
import {actor,staff,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
import {decryptSnapshot,evidenceStore,type EvidenceStore} from './kyc-evidence.js';
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const security=[{bearerAuth:[]}],params={type:'object',required:['id'],properties:{id:uuid}};
const schema=(properties:Record<string,unknown>,required:string[])=>({type:'object',additionalProperties:false,properties,required});
const version={type:'integer',minimum:1};
async function review(c:PoolClient,id:string,actorId:string,lock=false){
 const r=await c.query(`SELECT r.*,v.id revision_id,v.revision,v.submitted_by,v.submitted_data_encrypted,v.encryption_key_id,v.content_hash,a.id application_id,a.party_id,a.status application_status,a.current_revision,p.display_name,p.date_of_birth,p.nationality_id,p.residence_country_id,common_can_review($2,r.current_step_id) eligible,common_is_owner($2) is_owner,s.allow_owner_override FROM approval_requests r JOIN approval_subjects sub ON sub.id=r.subject_id JOIN application_versions v ON v.id=sub.application_version_id JOIN applications a ON a.id=v.application_id JOIN parties p ON p.id=a.party_id JOIN approval_workflow_steps s ON s.id=r.current_step_id WHERE r.id=$1 AND r.subject_type='identity_kyc' `+(lock?'FOR UPDATE OF r,a,p':''),[id,actorId]);
 if(!r.rowCount)throw new ApiError(404,'not_found');const x=r.rows[0];
 if(!x.eligible||x.status!=='pending'||(x.assigned_to!==actorId&&!(x.is_owner&&x.allow_owner_override)))throw new ApiError(403,'assigned_reviewer_required');
 if(x.revision!==x.current_revision||!['submitted','under_review'].includes(x.application_status))throw new ApiError(409,'stale_revision');
 return x;
}
async function audit(c:PoolClient,a:string,action:string,id:string){await c.query("INSERT INTO audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES($1,'user',$2,'application',$3)",[a,action,id])}
export function registerKycAdmin(app:FastifyInstance,pool:Pool,verify:Verify,store:EvidenceStore|undefined=evidenceStore()){
 app.get<{Params:{id:string}}>('/api/v1/staff/kyc/:id',{schema:{security,params}},async(req,reply)=>{
 const a=await actor(req,pool,verify);staff(a,'application.review');reply.header('Cache-Control','no-store');
 return tx(pool,async c=>{const x=await review(c,req.params.id,a.id,true);const data=decryptSnapshot(x.submitted_data_encrypted,x.encryption_key_id,x.content_hash.trim());
 const docs=await c.query("SELECT dv.id,d.document_type,dv.mime_type,dv.size_bytes FROM document_links l JOIN document_versions dv ON dv.id=l.document_version_id JOIN documents d ON d.id=dv.document_id WHERE l.application_version_id=$1 AND d.owner_party_id=$2 AND dv.scan_status='clean' AND d.status='active'",[x.revision_id,x.party_id]);
 const checks=await c.query('SELECT check_type,result,status,reviewed_by,reviewed_at,expires_at FROM compliance_checks WHERE application_version_id=$1 AND party_id=$2',[x.revision_id,x.party_id]);
 await audit(c,a.id,'kyc.review_view',x.application_id);
 return {applicationId:x.application_id,revision:x.revision,version:x.version,displayName:x.display_name,submission:data,documents:docs.rows,checks:checks.rows};
 });
 });
 app.get<{Params:{id:string;documentId:string}}>('/api/v1/staff/kyc/:id/documents/:documentId',{schema:{security,params:{type:'object',required:['id','documentId'],properties:{id:uuid,documentId:uuid}}}},async(req,reply)=>{
 const a=await actor(req,pool,verify);staff(a,'application.review');if(!store?.read)throw new ApiError(503,'document_storage_unavailable');
 const data=await tx(pool,async c=>{const x=await review(c,req.params.id,a.id,true);
 const r=await c.query("SELECT dv.* FROM document_links l JOIN document_versions dv ON dv.id=l.document_version_id JOIN documents d ON d.id=dv.document_id WHERE l.application_version_id=$1 AND dv.id=$2 AND d.owner_party_id=$3 AND d.status='active' AND dv.scan_status='clean'",[x.revision_id,req.params.documentId,x.party_id]);
 if(!r.rowCount)throw new ApiError(404,'not_found');const v=r.rows[0];
 const bytes=await store.read!(v.storage_key,v.encryption_key_id,v.sha256.trim());
 await c.query("INSERT INTO document_access_logs(document_version_id,actor_id,action,request_id) VALUES($1,$2,'download',$3)",[v.id,a.id,req.id]);
 return {bytes,mime:v.mime_type};});
 return reply.header('Cache-Control','no-store').header('Content-Disposition','attachment; filename="kyc-evidence"').header('X-Content-Type-Options','nosniff').type(data.mime).send(data.bytes);
 });
 app.post<{Params:{id:string};Body:{version:number;checkType:string;result:string;notes:string}}>('/api/v1/staff/kyc/:id/checks',{schema:{security,params,body:schema({version,checkType:{type:'string',enum:['identity','address','sanctions']},result:{type:'string',enum:['pass','fail','review']},notes:{type:'string',minLength:1,maxLength:1000}},['version','checkType','result','notes'])}},async req=>{
 const a=await actor(req,pool,verify);staff(a,'application.approve');return tx(pool,async c=>{const x=await review(c,req.params.id,a.id,true);if(x.version!==req.body.version)throw new ApiError(409,'stale_version');
 if(a.id===x.submitted_by||a.id===x.requested_by)throw new ApiError(403,'maker_checker');
 const r=await c.query("INSERT INTO compliance_checks(party_id,application_version_id,check_type,status,result,reviewed_by,reviewed_at,completed_at,notes,expires_at) VALUES($1,$2,$3,'completed',$4,$5,now(),now(),$6,now()+interval '24 hours') RETURNING id",[x.party_id,x.revision_id,req.body.checkType,req.body.result,a.id,req.body.notes]);
 const ver=await c.query('UPDATE approval_requests SET version=version+1 WHERE id=$1 RETURNING version',[x.id]);
 await audit(c,a.id,'kyc.check_recorded',x.application_id);return {checkId:r.rows[0].id,version:ver.rows[0].version};
 });
 });
 app.post<{Params:{id:string};Body:{version:number;action:string;reason?:string}}>('/api/v1/staff/kyc/:id/decision',{schema:{security,params,body:schema({version,action:{type:'string',enum:['approve','reject','return']},reason:{type:'string',minLength:1,maxLength:1000}},['version','action'])}},async req=>{
 const a=await actor(req,pool,verify);staff(a,'application.approve');const b=req.body;
 if(b.action!=='approve'&&!b.reason?.trim())throw new ApiError(400,'reason_required');
 return tx(pool,async c=>{
 const x=await review(c,req.params.id,a.id,true);
 if(x.version!==b.version)throw new ApiError(409,'stale_version');
 if(a.id===x.submitted_by||a.id===x.requested_by)throw new ApiError(403,'maker_checker');
 const snapshot=b.action==='approve'?decryptSnapshot(x.submitted_data_encrypted,x.encryption_key_id,x.content_hash.trim()) as {dateOfBirth:string;nationalityId:string;residenceId:string}:null;
 try{return (await c.query('SELECT public.kyc_decide_identity($1,$2,$3,$4,$5,$6,$7,$8) result',[a.id,req.params.id,b.version,b.action,b.reason??null,snapshot?.dateOfBirth??null,snapshot?.nationalityId??null,snapshot?.residenceId??null])).rows[0].result}
 catch(e){const err=e as {code?:string;message?:string};if(err.code==='42501')throw new ApiError(403,'assigned_reviewer_required');if(err.code==='40001'||err.code==='P0001')throw new ApiError(409,'decision_rejected');if(err.code==='P0002')throw new ApiError(404,'not_found');if(err.code==='22023')throw new ApiError(400,'invalid_decision');if(err.code==='23514')throw new ApiError(422,['kyc_eligibility_failed','compliance_checks_required','required_evidence_missing'].includes(err.message??'')?err.message!:'decision_rejected');throw e}

 });
 });
}
