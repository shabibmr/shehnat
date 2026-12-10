import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,customer,permission,staff,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
import {encryptSnapshot,decryptSnapshot,evidenceStore} from './kyc-evidence.js';
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const version={type:'integer',minimum:1};
const str=(max:number)=>({type:'string',minLength:1,maxLength:max});
const security=[{bearerAuth:[]}],params={type:'object',required:['id'],properties:{id:uuid}};
const body=(properties:Record<string,unknown>,required:string[])=>({type:'object',additionalProperties:false,properties,required});
interface Profile {version:number;tradingName:string;registrationCountryId:string;registrationNumber?:string;activities:string;yearsOfExperience:number;previousShipmentCount:number;documentVersionId:string;acknowledged:boolean}
export function registerManager(app:FastifyInstance,pool:Pool,verify:Verify){
 const store=evidenceStore();
 app.get('/api/v1/me/manager-profile',{schema:{security}},async req=>{
 const a=await actor(req,pool,verify);const p=customer(a);
 return {profile:(await pool.query('SELECT trading_name,registration_country_id,registration_number,trading_activities,years_of_experience,previous_shipment_count,exposure_limit,approved_at,version FROM manager_profiles WHERE party_id=$1',[p])).rows[0]??null,role:(await pool.query("SELECT status FROM party_roles WHERE party_id=$1 AND role_code='manager'",[p])).rows[0]?.status??null};
 });
 app.post<{Params:{id:string};Body:Profile}>('/api/v1/me/manager-applications/:id/submit',{schema:{security,params,body:body({version,tradingName:str(200),registrationCountryId:uuid,registrationNumber:str(100),activities:str(1500),yearsOfExperience:{type:'integer',minimum:0,maximum:100},previousShipmentCount:{type:'integer',minimum:0,maximum:100000},documentVersionId:uuid,acknowledged:{type:'boolean',const:true}},['version','tradingName','registrationCountryId','activities','yearsOfExperience','previousShipmentCount','documentVersionId','acknowledged'])}},async req=>{
 const a=await actor(req,pool,verify);permission(a,'application.submit');const p=customer(a),b=req.body,enc=encryptSnapshot(b);
 return tx(pool,async c=>{
 const r=await c.query("SELECT * FROM applications WHERE id=$1 AND party_id=$2 FOR UPDATE",[req.params.id,p]);if(!r.rowCount)throw new ApiError(404,'not_found');const x=r.rows[0];
 if(x.application_type!=='manager_registration'||!['draft','rejected'].includes(x.status)||x.version!==b.version)throw new ApiError(409,'invalid_application_state');
 const eligible=await c.query(`SELECT p.id FROM parties p JOIN users u ON u.id=p.user_id WHERE p.id=$1 AND p.status='active' AND p.kyc_status='approved' AND u.status='active' AND NOT EXISTS(SELECT 1 FROM party_roles WHERE party_id=p.id AND role_code='manager' AND status IN ('active','suspended','revoked')) AND NOT EXISTS(SELECT 1 FROM party_restrictions WHERE party_id=p.id AND restriction_type IN ('listing_block','account_suspension') AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now()) AND released_at IS NULL) FOR UPDATE OF p`,[p]);if(!eligible.rowCount)throw new ApiError(422,'manager_not_eligible');
 const country=await c.query("SELECT id FROM countries WHERE id=$1 AND is_active AND NOT EXISTS(SELECT 1 FROM country_restrictions WHERE country_id=$1 AND restriction_type IN ('registration','all') AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now()) AND revoked_at IS NULL)",[b.registrationCountryId]);if(!country.rowCount)throw new ApiError(422,'country_restricted');
 const doc=await c.query("SELECT dv.id FROM document_versions dv JOIN documents d ON d.id=dv.document_id WHERE dv.id=$1 AND d.owner_party_id=$2 AND d.document_type='trading_profile' AND d.status='active' AND dv.scan_status='clean'",[b.documentVersionId,p]);if(!doc.rowCount)throw new ApiError(422,'trading_evidence_required');
 const w=await c.query("SELECT w.id,s.id step_id FROM approval_workflows w JOIN LATERAL(SELECT id FROM approval_workflow_steps WHERE workflow_id=w.id ORDER BY sequence_no LIMIT 1)s ON true WHERE w.code='manager_registration' AND w.subject_type='manager_registration' AND w.status='published'");if(w.rowCount!==1)throw new ApiError(503,'manager_workflow_unavailable');
 const revision=x.current_revision+1;
 const v=(await c.query("INSERT INTO application_versions(application_id,revision,submitted_data_encrypted,encryption_key_id,submitted_by,content_hash) VALUES($1,$2,$3,$4,$5,$6) RETURNING id",[x.id,revision,enc.bytes,enc.keyId,a.id,enc.hash])).rows[0].id;
 await c.query("INSERT INTO document_links(document_version_id,application_version_id,purpose,linked_by) VALUES($1,$2,'trading_profile',$3)",[b.documentVersionId,v,a.id]);
 await c.query("UPDATE applications SET status='submitted',current_revision=$1,submitted_at=now(),rejected_at=NULL,decision_reason=NULL,version=version+1,updated_at=now() WHERE id=$2",[revision,x.id]);
 const sub=(await c.query("INSERT INTO approval_subjects(subject_type,application_version_id) VALUES('manager_registration',$1) RETURNING id",[v])).rows[0].id;
 const approval=(await c.query("INSERT INTO approval_requests(subject_id,subject_type,workflow_id,requested_by,current_step_id) VALUES($1,'manager_registration',$2,$3,$4) RETURNING id",[sub,w.rows[0].id,a.id,w.rows[0].step_id])).rows[0].id;
 await c.query("INSERT INTO audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES($1,'user','manager.submit','application',$2)",[a.id,x.id]);
 await c.query("INSERT INTO outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key) VALUES('manager.submitted','application',$1,$2)",[x.id,'manager:'+v+':submitted']);
 return {applicationId:x.id,revision,approvalRequestId:approval,status:'submitted',version:x.version+1};
 });
 });
 const review=async(c:import('pg').PoolClient,id:string,uid:string)=>{
 const r=await c.query(`SELECT r.*,v.id revision_id,v.revision,v.submitted_by,v.submitted_data_encrypted,v.encryption_key_id,v.content_hash,a.id application_id,a.party_id,a.current_revision,a.status application_status,p.user_id,p.kyc_status,p.status party_status,common_can_review($2,r.current_step_id) eligible,common_is_owner($2) is_owner,s.allow_owner_override FROM approval_requests r JOIN approval_subjects sub ON sub.id=r.subject_id JOIN application_versions v ON v.id=sub.application_version_id JOIN applications a ON a.id=v.application_id JOIN parties p ON p.id=a.party_id JOIN approval_workflow_steps s ON s.id=r.current_step_id WHERE r.id=$1 AND r.subject_type='manager_registration' FOR UPDATE OF r,a,p`,[id,uid]);
 if(!r.rowCount)throw new ApiError(404,'not_found');const x=r.rows[0];
 if(!x.eligible||x.status!=='pending'||(x.assigned_to!==uid&&!(x.is_owner&&x.allow_owner_override)))throw new ApiError(403,'assigned_reviewer_required');
 if(x.revision!==x.current_revision||!['submitted','under_review'].includes(x.application_status))throw new ApiError(409,'stale_revision');
 return x;
 };
 app.get<{Params:{id:string}}>('/api/v1/staff/manager-applications/:id',{schema:{security,params}},async(req,reply)=>{
 const a=await actor(req,pool,verify);staff(a,'application.review');reply.header('Cache-Control','no-store');
 return tx(pool,async c=>{const x=await review(c,req.params.id,a.id);const profile=decryptSnapshot(x.submitted_data_encrypted,x.encryption_key_id,x.content_hash.trim());const docs=(await c.query("SELECT dv.id,dv.mime_type,d.document_type FROM document_links l JOIN document_versions dv ON dv.id=l.document_version_id JOIN documents d ON d.id=dv.document_id WHERE l.application_version_id=$1 AND d.owner_party_id=$2 AND d.status='active' AND dv.scan_status='clean'",[x.revision_id,x.party_id])).rows;await c.query("INSERT INTO audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES($1,'user','manager.review_view','application',$2)",[a.id,x.application_id]);return {applicationId:x.application_id,version:x.version,profile,documents:docs};});
 });
 app.get<{Params:{id:string;documentId:string}}>('/api/v1/staff/manager-applications/:id/documents/:documentId',{schema:{security,params:{type:'object',required:['id','documentId'],properties:{id:uuid,documentId:uuid}}}},async(req,reply)=>{
 const a=await actor(req,pool,verify);staff(a,'application.review');if(!store?.read)throw new ApiError(503,'document_storage_unavailable');
 const data=await tx(pool,async c=>{const x=await review(c,req.params.id,a.id);const r=await c.query("SELECT dv.* FROM document_links l JOIN document_versions dv ON dv.id=l.document_version_id JOIN documents d ON d.id=dv.document_id WHERE l.application_version_id=$1 AND dv.id=$2 AND d.owner_party_id=$3 AND d.status='active' AND dv.scan_status='clean' AND d.document_type='trading_profile'",[x.revision_id,req.params.documentId,x.party_id]);if(!r.rowCount)throw new ApiError(404,'not_found');const v=r.rows[0],bytes=await store.read!(v.storage_key,v.encryption_key_id,v.sha256.trim());await c.query("INSERT INTO document_access_logs(document_version_id,actor_id,action,request_id) VALUES($1,$2,'download',$3)",[v.id,a.id,req.id]);return {bytes,mime:v.mime_type};});
 return reply.header('Cache-Control','no-store').header('Content-Disposition','attachment; filename="trading-evidence"').type(data.mime).send(data.bytes);
 });
 app.post<{Params:{id:string};Body:{version:number;action:string;reason?:string;exposureLimitCents?:string;tradingVerified?:boolean}}>('/api/v1/staff/manager-applications/:id/decision',{schema:{security,params,body:body({version,action:{type:'string',enum:['approve','reject','return']},reason:str(1000),exposureLimitCents:{type:'string',pattern:'^[0-9]{1,18}$'},tradingVerified:{type:'boolean'}},['version','action'])}},async req=>{
 const a=await actor(req,pool,verify);staff(a,'application.approve');const b=req.body;if(b.action!=='approve'&&!b.reason?.trim())throw new ApiError(400,'reason_required');
 return tx(pool,async c=>{const x=await review(c,req.params.id,a.id);if(x.version!==b.version)throw new ApiError(409,'stale_version');if(a.id===x.submitted_by||a.id===x.requested_by)throw new ApiError(403,'maker_checker');
 const p=decryptSnapshot(x.submitted_data_encrypted,x.encryption_key_id,x.content_hash.trim()) as Profile;
 if(b.action==='approve'){
 if(!b.tradingVerified||!b.exposureLimitCents||BigInt(b.exposureLimitCents)<=0n||!x.is_owner)throw new ApiError(422,'owner_verification_and_exposure_required');
 const e=await c.query(`SELECT EXISTS(SELECT 1 FROM parties p JOIN users u ON u.id=p.user_id JOIN countries co ON co.id=$2 WHERE p.id=$1 AND p.status='active' AND p.kyc_status='approved' AND u.status='active' AND co.is_active AND NOT EXISTS(SELECT 1 FROM country_restrictions WHERE country_id IN (co.id,p.residence_country_id) AND restriction_type IN ('registration','all') AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now()) AND revoked_at IS NULL) AND NOT EXISTS(SELECT 1 FROM party_restrictions WHERE party_id=p.id AND restriction_type IN ('listing_block','account_suspension') AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now()) AND released_at IS NULL) AND NOT EXISTS(SELECT 1 FROM party_roles WHERE party_id=p.id AND role_code='manager' AND status IN ('active','suspended','revoked'))) ok`,[x.party_id,p.registrationCountryId]);if(!e.rows[0].ok)throw new ApiError(422,'manager_not_eligible');
 const docs=await c.query("SELECT dv.id FROM document_links l JOIN document_versions dv ON dv.id=l.document_version_id JOIN documents d ON d.id=dv.document_id WHERE l.application_version_id=$1 AND d.owner_party_id=$2 AND dv.id=$3 AND d.status='active' AND dv.scan_status='clean' AND d.document_type='trading_profile'",[x.revision_id,x.party_id,p.documentVersionId]);if(!docs.rowCount)throw new ApiError(422,'trading_evidence_required');
 }
 try{await c.query('INSERT INTO approval_actions(request_id,workflow_id,step_id,actor_id,action,reason) VALUES($1,$2,$3,$4,$5,$6)',[x.id,x.workflow_id,x.current_step_id,a.id,b.action,b.reason??null])}catch(e){if((e as {code?:string}).code==='P0001')throw new ApiError(409,'decision_rejected');throw e}
 const result=(await c.query('SELECT status,version FROM approval_requests WHERE id=$1',[x.id])).rows[0];
 if(result.status==='pending')return result;
 if(result.status==='approved'){
 await c.query("INSERT INTO manager_profiles(party_id,trading_name,registration_country_id,registration_number,trading_activities,years_of_experience,previous_shipment_count,exposure_limit,approved_at) VALUES($1,$2,$3,$4,$5,$6,$7,$8,now())",[x.party_id,p.tradingName,p.registrationCountryId,p.registrationNumber??null,p.activities,p.yearsOfExperience,p.previousShipmentCount,b.exposureLimitCents]);
 const role=await c.query("INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES($1,'manager','active',$2,now()) ON CONFLICT(party_id,role_code) DO UPDATE SET status='active',approved_by=excluded.approved_by,approved_at=excluded.approved_at,version=party_roles.version+1,updated_at=now() WHERE party_roles.status IN ('pending','rejected') RETURNING id",[x.party_id,a.id]);if(role.rowCount!==1)throw new ApiError(409,'manager_role_requires_review');
 await c.query("UPDATE applications SET status='approved',approved_at=now(),version=version+1,updated_at=now() WHERE id=$1",[x.application_id]);
 }else await c.query("UPDATE applications SET status='rejected',rejected_at=now(),decision_reason=$2,version=version+1,updated_at=now() WHERE id=$1",[x.application_id,b.reason]);
 await c.query("INSERT INTO audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES($1,'user',$2,'application',$3,$4)",[a.id,'manager.'+result.status,x.application_id,JSON.stringify(result.status==='approved'?{tradingVerified:true,exposureLimitCents:b.exposureLimitCents}:{})]);
 await c.query("INSERT INTO notifications(recipient_user_id,channel,template_code,dedupe_key,status,delivered_at) VALUES($1,'in_app',$2,$3,'delivered',now())",[x.user_id,'manager.'+result.status,'manager:'+x.revision_id+':notification']);
 await c.query("INSERT INTO outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key) VALUES($1,'application',$2,$3)",['manager.'+result.status,x.application_id,'manager:'+x.revision_id+':'+result.status]);
 return {...result,managerActivated:result.status==='approved'};
 });
 });
}
