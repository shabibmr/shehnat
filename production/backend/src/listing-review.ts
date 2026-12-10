import type {FastifyInstance} from 'fastify';
import type {Pool,PoolClient} from 'pg';
import {actor,customer,permission,staff,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const params={type:'object',required:['id'],properties:{id:uuid}},security=[{bearerAuth:[]}],version={type:'integer',minimum:1};
const schema=(properties:Record<string,unknown>,required:string[])=>({type:'object',additionalProperties:false,properties,required});
async function review(c:PoolClient,id:string,uid:string){
 const r=await c.query(`SELECT r.*,v.id listing_version_id,v.revision,l.id listing_id,l.current_revision,l.status listing_status,common_can_review($2,r.current_step_id) eligible,common_is_owner($2) owner,s.allow_owner_override FROM approval_requests r JOIN approval_subjects sub ON sub.id=r.subject_id JOIN listing_versions v ON v.id=sub.listing_version_id JOIN listings l ON l.id=v.listing_id JOIN approval_workflow_steps s ON s.id=r.current_step_id WHERE r.id=$1 AND r.subject_type='listing_review' FOR UPDATE OF r,l`,[id,uid]);if(!r.rowCount)throw new ApiError(404,'not_found');const x=r.rows[0];
 if(!x.eligible||x.status!=='pending'||(x.assigned_to!==uid&&!(x.owner&&x.allow_owner_override)))throw new ApiError(403,'assigned_reviewer_required');if(x.listing_status!=='in_review'||x.revision!==x.current_revision)throw new ApiError(409,'stale_review');return x;
}
export function registerListingReview(app:FastifyInstance,pool:Pool,verify:Verify){
 app.post<{Params:{id:string};Body:{version:number}}>('/api/v1/me/listings/:id/review-request',{schema:{security,params,body:schema({version},['version'])}},async req=>{
 const a=await actor(req,pool,verify);permission(a,'listing.create');const p=customer(a);
 return tx(pool,async c=>{const l=(await c.query('SELECT * FROM listings WHERE id=$1 AND manager_party_id=$2 FOR UPDATE',[req.params.id,p])).rows[0];if(!l)throw new ApiError(404,'not_found');if(l.status!=='in_review'||l.version!==req.body.version)throw new ApiError(409,'stale_listing');
 const v=(await c.query('SELECT id FROM listing_versions WHERE listing_id=$1 AND revision=$2',[l.id,l.current_revision])).rows[0];
 const old=(await c.query('SELECT r.id,r.status,r.version FROM approval_subjects s JOIN approval_requests r ON r.subject_id=s.id WHERE s.listing_version_id=$1',[v.id])).rows[0];if(old)return old;
 const w=(await c.query("SELECT w.id,s.id step_id FROM approval_workflows w JOIN LATERAL(SELECT id FROM approval_workflow_steps WHERE workflow_id=w.id ORDER BY sequence_no LIMIT 1)s ON true WHERE w.code='listing_review' AND w.status='published'")).rows[0];if(!w)throw new ApiError(503,'listing_workflow_unavailable');
 const sub=(await c.query("INSERT INTO approval_subjects(subject_type,listing_version_id) VALUES('listing_review',$1) RETURNING id",[v.id])).rows[0].id;
 return (await c.query("INSERT INTO approval_requests(subject_id,subject_type,workflow_id,requested_by,current_step_id) VALUES($1,'listing_review',$2,$3,$4) RETURNING id,status,version",[sub,w.id,a.id,w.step_id])).rows[0];
 });
 });
 app.post<{Params:{id:string};Body:{version:number}}>('/api/v1/me/listings/:id/reopen',{schema:{security,params,body:schema({version},['version'])}},async req=>{
 const a=await actor(req,pool,verify);permission(a,'listing.create');const p=customer(a);
 return tx(pool,async c=>{const r=await c.query("UPDATE listings SET status='draft',version=version+1 WHERE id=$1 AND manager_party_id=$2 AND status='rejected' AND version=$3 RETURNING id,version,status",[req.params.id,p,req.body.version]);if(!r.rowCount)throw new ApiError(409,'reopen_rejected');await c.query("INSERT INTO audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES($1,'user','listing.reopen','listing',$2)",[a.id,req.params.id]);return r.rows[0]});
 });
 app.get<{Params:{id:string}}>('/api/v1/staff/listing-reviews/:id',{schema:{security,params}},async req=>{const a=await actor(req,pool,verify);staff(a,'application.review');return tx(pool,async c=>{const x=await review(c,req.params.id,a.id);return {id:x.id,listingId:x.listing_id,revision:x.revision,version:x.version,assessments:(await c.query('SELECT id,market_price_cents,assessment,outcome,assessed_by,created_at FROM listing_market_assessments WHERE listing_version_id=$1 ORDER BY created_at DESC,id DESC',[x.listing_version_id])).rows}})});
 app.post<{Params:{id:string};Body:{version:number;marketPriceCents:string;assessment:string;outcome:string}}>('/api/v1/staff/listing-reviews/:id/assessment',{schema:{security,params,body:schema({version,marketPriceCents:{type:'string',pattern:'^[1-9][0-9]{0,17}$'},assessment:{type:'string',minLength:1,maxLength:2000},outcome:{type:'string',enum:['acceptable','unacceptable','review']}},['version','marketPriceCents','assessment','outcome'])}},async req=>{
 const a=await actor(req,pool,verify);staff(a,'application.approve');return tx(pool,async c=>{const x=await review(c,req.params.id,a.id);if(x.version!==req.body.version)throw new ApiError(409,'stale_version');const id=(await c.query('INSERT INTO listing_market_assessments(listing_version_id,assessed_by,market_price_cents,assessment,outcome) VALUES($1,$2,$3,$4,$5) RETURNING id',[x.listing_version_id,a.id,req.body.marketPriceCents,req.body.assessment,req.body.outcome])).rows[0].id;
 const v=(await c.query('UPDATE approval_requests SET version=version+1 WHERE id=$1 RETURNING version',[x.id])).rows[0].version;await c.query("INSERT INTO audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES($1,'user','listing.assessment','listing_market_assessment',$2)",[a.id,id]);return {id,version:v}});
 });
 app.post<{Params:{id:string};Body:{version:number;action:string;reason?:string}}>('/api/v1/staff/listing-reviews/:id/decision',{schema:{security,params,body:schema({version,action:{type:'string',enum:['approve','reject','return']},reason:{type:'string',minLength:1,maxLength:1000}},['version','action'])}},async req=>{
 const a=await actor(req,pool,verify);staff(a,'application.approve');if(req.body.action!=='approve'&&!req.body.reason?.trim())throw new ApiError(400,'reason_required');
 return tx(pool,async c=>{const x=await review(c,req.params.id,a.id);if(x.version!==req.body.version)throw new ApiError(409,'stale_version');
 try{await c.query('INSERT INTO approval_actions(request_id,workflow_id,step_id,actor_id,action,reason) VALUES($1,$2,$3,$4,$5,$6)',[x.id,x.workflow_id,x.current_step_id,a.id,req.body.action,req.body.reason??null])}catch(e){if((e as {code?:string}).code==='P0001')throw new ApiError(422,'listing_decision_rejected');throw e}
 const r=(await c.query('SELECT status,version FROM approval_requests WHERE id=$1',[x.id])).rows[0];const l=(await c.query('SELECT status,version FROM listings WHERE id=$1',[x.listing_id])).rows[0];return {...r,listingStatus:l.status,listingVersion:l.version};
 });
 });
}
