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
interface Upload{documentType:string;mimeType:string;filename:string;base64:string}
interface Submit{version:number;dateOfBirth:string;nationalityId:string;residenceId:string;occupation:string;sourceOfFunds:string;idType:string;idNumber:string;documentVersionIds:string[];acknowledged:boolean}
export function registerKycRoutes(app:FastifyInstance,pool:Pool,verify:Verify,store:EvidenceStore|undefined=evidenceStore()){
 app.post<{Body:Upload}>('/api/v1/me/documents',{bodyLimit:7100000,schema:{security,body:body({documentType:{type:'string',enum:['photo_id','proof_of_address','trading_profile','listing_evidence']},mimeType:{type:'string',enum:['application/pdf','image/jpeg','image/png']},filename:str(200),base64:str(6990508)},['documentType','mimeType','filename','base64'])},config:{rateLimit:{max:8,timeWindow:'1 minute'}}},async(req,reply)=>{
 const a=await actor(req,pool,verify);permission(a,'application.submit');const p=customer(a);
 if(!store)throw new ApiError(503,'document_storage_unavailable');
 const data=decodeEvidence(req.body.base64,req.body.mimeType);
 const saved=await store.save(data,req.body.mimeType);
 try{
 const result=await tx(pool,async c=>{
 const d=await c.query('INSERT INTO documents(owner_party_id,document_type,created_by) VALUES($1,$2,$3) RETURNING id',[p,req.body.documentType,a.id]);
 const v=await c.query("INSERT INTO document_versions(document_id,revision,original_filename,mime_type,size_bytes,sha256,storage_key,encryption_key_id,scan_status,uploaded_by) VALUES($1,1,$2,$3,$4,$5,$6,$7,'clean',$8) RETURNING id",[d.rows[0].id,req.body.filename.replace(/[\\/\x00-\x1f]/g,'_'),req.body.mimeType,data.length,saved.sha256,saved.storageKey,saved.keyId,a.id]);
 await c.query("INSERT INTO audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES($1,'user','document.upload','document_version',$2)",[a.id,v.rows[0].id]);
 return {documentId:d.rows[0].id,documentVersionId:v.rows[0].id,scanStatus:'clean'};
 });return reply.code(201).send(result);
 }catch(e){/* Orphaned encrypted objects require controlled reconciliation; do not delete on ambiguous commit. */throw e}
 });
 app.post<{Params:{id:string};Body:Submit}>('/api/v1/me/applications/:id/submit',{schema:{security,params,body:body({version:{type:'integer',minimum:1},dateOfBirth:{type:'string',pattern:'^[0-9]{4}-[0-9]{2}-[0-9]{2}$'},nationalityId:uuid,residenceId:uuid,occupation:str(200),sourceOfFunds:str(200),idType:{type:'string',enum:['passport','national_id','drivers_licence','residence_permit']},idNumber:str(200),documentVersionIds:{type:'array',items:uuid,minItems:2,maxItems:2,uniqueItems:true},acknowledged:{type:'boolean',const:true}},['version','dateOfBirth','nationalityId','residenceId','occupation','sourceOfFunds','idType','idNumber','documentVersionIds','acknowledged'])}},async req=>{
 const a=await actor(req,pool,verify);permission(a,'application.submit');const p=customer(a),b=req.body;
 const dob=new Date(b.dateOfBirth+'T00:00:00Z');if(!Number.isFinite(dob.getTime())||dob.toISOString().slice(0,10)!==b.dateOfBirth)throw new ApiError(400,'invalid_birth_date');
 const encrypted=encryptSnapshot(b);
 return tx(pool,async c=>{
 const ar=await c.query("SELECT * FROM applications WHERE id=$1 AND party_id=$2 FOR UPDATE",[req.params.id,p]);if(!ar.rowCount)throw new ApiError(404,'not_found');
 const x=ar.rows[0];if(x.application_type!=='identity_kyc'||!['draft','rejected'].includes(x.status)||x.version!==b.version)throw new ApiError(409,'invalid_application_state');
 const pr=await c.query("SELECT status,kyc_status FROM parties WHERE id=$1 FOR UPDATE",[p]);if(pr.rows[0].status!=='active'||pr.rows[0].kyc_status==='approved')throw new ApiError(409,'invalid_party_state');
 const check=await c.query("SELECT $1::date <= current_date - interval '18 years' AS adult, EXISTS(SELECT 1 FROM countries WHERE id=$2 AND is_active) AS nationality, EXISTS(SELECT 1 FROM countries WHERE id=$3 AND is_active) AS residence, EXISTS(SELECT 1 FROM country_restrictions WHERE country_id=$3 AND restriction_type IN ('registration','all') AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now()) AND revoked_at IS NULL) AS restricted",[b.dateOfBirth,b.nationalityId,b.residenceId]);
 const q=check.rows[0];if(!q.adult||!q.nationality||!q.residence||q.restricted)throw new ApiError(422,'kyc_eligibility_failed');
 const docs=await c.query("SELECT dv.id,d.document_type FROM document_versions dv JOIN documents d ON d.id=dv.document_id WHERE dv.id=ANY($1::uuid[]) AND d.owner_party_id=$2 AND d.status='active' AND dv.scan_status='clean'",[b.documentVersionIds,p]);
 if(docs.rowCount!==2||new Set(docs.rows.map(d=>d.document_type)).size!==2||!docs.rows.some(d=>d.document_type==='photo_id')||!docs.rows.some(d=>d.document_type==='proof_of_address'))throw new ApiError(422,'required_evidence_missing');
 const w=await c.query("SELECT w.id,s.id step_id FROM approval_workflows w JOIN LATERAL(SELECT id FROM approval_workflow_steps WHERE workflow_id=w.id ORDER BY sequence_no LIMIT 1)s ON true WHERE w.code='identity_kyc' AND w.subject_type='identity_kyc' AND w.status='published'");if(w.rowCount!==1)throw new ApiError(503,'kyc_workflow_unavailable');
 const revision=x.current_revision+1;
 const v=await c.query("INSERT INTO application_versions(application_id,revision,submitted_data_encrypted,encryption_key_id,submitted_by,content_hash) VALUES($1,$2,$3,$4,$5,$6) RETURNING id",[x.id,revision,encrypted.bytes,encrypted.keyId,a.id,encrypted.hash]);const vid=v.rows[0].id;
 for(const d of docs.rows)await c.query("INSERT INTO document_links(document_version_id,application_version_id,purpose,linked_by) VALUES($1,$2,$3,$4)",[d.id,vid,d.document_type,a.id]);
 await c.query("UPDATE parties SET date_of_birth=$1,nationality_id=$2,residence_country_id=$3,occupation=$4,source_of_funds=$5,kyc_status='pending',version=version+1,updated_at=now() WHERE id=$6",[b.dateOfBirth,b.nationalityId,b.residenceId,b.occupation,b.sourceOfFunds,p]);
 await c.query("UPDATE applications SET status='submitted',current_revision=$1,submitted_at=now(),rejected_at=NULL,decision_reason=NULL,version=version+1,updated_at=now() WHERE id=$2",[revision,x.id]);
 const sub=await c.query("INSERT INTO approval_subjects(subject_type,application_version_id) VALUES('identity_kyc',$1) RETURNING id",[vid]);
 const approval=await c.query("INSERT INTO approval_requests(subject_id,subject_type,workflow_id,requested_by,current_step_id) VALUES($1,'identity_kyc',$2,$3,$4) RETURNING id",[sub.rows[0].id,w.rows[0].id,a.id,w.rows[0].step_id]);
 await c.query("INSERT INTO audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES($1,'user','kyc.submit','application',$2)",[a.id,x.id]);
 await c.query("INSERT INTO outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key) VALUES('kyc.submitted','application',$1,$2)",[x.id,'kyc:'+vid+':submitted']);
 return {applicationId:x.id,revision,status:'submitted',approvalRequestId:approval.rows[0].id,version:x.version+1};
 });
 });
}
