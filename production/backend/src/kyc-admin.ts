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
 if(b.action==='approve'){
 const snapshot=decryptSnapshot(x.submitted_data_encrypted,x.encryption_key_id,x.content_hash.trim()) as {dateOfBirth:string;nationalityId:string;residenceId:string};
 const eligible=await c.query(`SELECT EXISTS(SELECT 1 FROM parties p JOIN users u ON u.id=p.user_id JOIN countries n ON n.id=p.nationality_id JOIN countries r ON r.id=p.residence_country_id WHERE p.id=$1 AND p.status='active' AND p.kyc_status='pending' AND u.status='active' AND p.date_of_birth=$2::date AND p.nationality_id=$3 AND p.residence_country_id=$4 AND p.date_of_birth<=current_date-interval '18 years' AND n.is_active AND r.is_active AND NOT EXISTS(SELECT 1 FROM country_restrictions c WHERE c.country_id=r.id AND c.restriction_type IN ('registration','all') AND c.effective_from<=now() AND (c.effective_to IS NULL OR c.effective_to>now()) AND c.revoked_at IS NULL) AND NOT EXISTS(SELECT 1 FROM party_restrictions pr WHERE pr.party_id=p.id AND pr.restriction_type IN ('account_suspension','investment_block') AND pr.effective_from<=now() AND (pr.effective_to IS NULL OR pr.effective_to>now()) AND pr.released_at IS NULL)) AS ok`,[x.party_id,snapshot.dateOfBirth,snapshot.nationalityId,snapshot.residenceId]);
 if(!eligible.rows[0].ok)throw new ApiError(422,'kyc_eligibility_failed');
 const checks=await c.query("SELECT DISTINCT ON (check_type) check_type,result,status,expires_at>now() AS fresh FROM compliance_checks WHERE application_version_id=$1 AND party_id=$2 AND check_type IN ('identity','address','sanctions') ORDER BY check_type,created_at DESC,id DESC",[x.revision_id,x.party_id]);
 if(checks.rowCount!==3||checks.rows.some(y=>y.result!=='pass'||y.status!=='completed'||!y.fresh))throw new ApiError(422,'compliance_checks_required');
 const docs=await c.query("SELECT DISTINCT d.document_type FROM document_links l JOIN document_versions dv ON dv.id=l.document_version_id JOIN documents d ON d.id=dv.document_id WHERE l.application_version_id=$1 AND d.owner_party_id=$2 AND d.status='active' AND dv.scan_status='clean' AND d.document_type IN ('photo_id','proof_of_address')",[x.revision_id,x.party_id]);
 if(docs.rowCount!==2)throw new ApiError(422,'required_evidence_missing');
 }
 try{await c.query('INSERT INTO approval_actions(request_id,workflow_id,step_id,actor_id,action,reason) VALUES($1,$2,$3,$4,$5,$6)',[x.id,x.workflow_id,x.current_step_id,a.id,b.action,b.reason??null])}catch(e){if((e as {code?:string}).code==='P0001')throw new ApiError(409,'decision_rejected');throw e}
 const result=(await c.query('SELECT status,version FROM approval_requests WHERE id=$1',[x.id])).rows[0];
 if(result.status==='pending')return result;
 if(result.status==='approved'){
 await c.query("UPDATE applications SET status='approved',approved_at=now(),version=version+1,updated_at=now() WHERE id=$1",[x.application_id]);
 await c.query("UPDATE parties SET kyc_status='approved',kyc_verified_at=now(),version=version+1,updated_at=now() WHERE id=$1",[x.party_id]);
 const role=await c.query("INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES($1,'investor','active',$2,now()) ON CONFLICT(party_id,role_code) DO UPDATE SET status='active',approved_by=excluded.approved_by,approved_at=excluded.approved_at,version=party_roles.version+1,updated_at=now() WHERE party_roles.status IN ('pending','rejected') RETURNING id",[x.party_id,a.id]);
 if(role.rowCount!==1)throw new ApiError(409,'investor_role_requires_review');
 }else{
 await c.query("UPDATE applications SET status='rejected',rejected_at=now(),decision_reason=$2,version=version+1,updated_at=now() WHERE id=$1",[x.application_id,b.reason]);
 await c.query("UPDATE parties SET kyc_status='rejected',version=version+1,updated_at=now() WHERE id=$1",[x.party_id]);
 }
 await audit(c,a.id,'kyc.'+result.status,x.application_id);
 await c.query("INSERT INTO outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key) VALUES($1,'application',$2,$3)",['kyc.'+result.status,x.application_id,'kyc:'+x.revision_id+':'+result.status]);
 const user=(await c.query('SELECT user_id FROM parties WHERE id=$1',[x.party_id])).rows[0].user_id;
 await c.query("INSERT INTO notifications(recipient_user_id,channel,template_code,dedupe_key,status,delivered_at) VALUES($1,'in_app',$2,$3,'delivered',now())",[user,'kyc.'+result.status,'kyc:'+x.revision_id+':notification']);
 return {...result,investorActivated:result.status==='approved'};
 });
 });
}
