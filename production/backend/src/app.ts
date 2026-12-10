import Fastify from 'fastify';
import swagger from '@fastify/swagger';
import swaggerUi from '@fastify/swagger-ui';
import helmet from '@fastify/helmet';
import rateLimit from '@fastify/rate-limit';
import type {Pool} from 'pg';
import type {Config} from './config.js';
import {actor,identity,permission,customer,staff,verifier,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
import {registerKycRoutes} from './kyc-routes.js';
import {registerKycAdmin} from './kyc-admin.js';
import {registerManager} from './manager.js';
import {registerListings} from './listings.js';
import {registerListingReview} from './listing-review.js';
import {registerWallet} from './wallet.js';
import {registerFunding} from './funding.js';
import {registerTreasury} from './treasury.js';
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const str=(max:number)=>({type:'string',minLength:1,maxLength:max});
const body=(properties:Record<string,unknown>,required:string[])=>({type:'object',additionalProperties:false,properties,required});
const security=[{bearerAuth:[]}];
const params={type:'object',required:['id'],properties:{id:uuid}};
export async function buildApp(config:Config,pool:Pool,verify:Verify=verifier(config)){
 const app=Fastify({logger:{redact:['req.headers.authorization','req.headers.cookie']},bodyLimit:1024*1024,ajv:{customOptions:{removeAdditional:false,coerceTypes:false}}});
 await app.register(helmet);await app.register(rateLimit,{max:100,timeWindow:'1 minute'});
 await app.register(swagger,{openapi:{info:{title:'SHEHNAT API',version:'0.1.0'},components:{securitySchemes:{bearerAuth:{type:'http',scheme:'bearer',bearerFormat:'JWT'}}}}});
 if(config.swagger)await app.register(swaggerUi,{routePrefix:'/documentation'});
 app.setErrorHandler((e,req,reply)=>{const status=e instanceof ApiError?e.statusCode:(e as {validation?:unknown})?.validation?400:(e as {statusCode?:number})?.statusCode===429?429:500;if(status===500)req.log.error({code:'internal_error'},'request failed');void reply.code(status).send({code:e instanceof ApiError?e.code:status===400?'invalid_request':status===429?'rate_limited':'internal_error',requestId:req.id})});
 app.get('/health/live',async()=>({status:'ok'}));
 app.get('/health/ready',async()=>{await pool.query('SELECT 1');return {status:'ok'}});
 app.get('/api/v1/meta/countries',async()=>({items:(await pool.query('SELECT id,iso2,iso3,name,phone_code FROM countries WHERE is_active ORDER BY name')).rows}));
 app.get('/api/v1/meta/categories',async()=>({items:(await pool.query('SELECT id,code,name,parent_id FROM product_categories WHERE is_active ORDER BY sort_order,name')).rows}));
 app.post<{Body:{firstName:string;displayName:string}}>('/api/v1/auth/register',{schema:{security,body:body({firstName:str(100),displayName:str(200)},['firstName','displayName'])},config:{rateLimit:{max:10,timeWindow:'1 minute'}}},async(req,reply)=>{
 const i=await identity(req,verify);if(!i.emailVerified||!i.email||i.email.length>254||!i.email.includes('@'))throw new ApiError(403,'verified_email_required');
 const result=await tx(pool,async c=>{
 const existing=await c.query('SELECT id,account_type,status FROM users WHERE oidc_issuer=$1 AND oidc_subject=$2',[i.issuer,i.subject]);
 if(existing.rowCount)throw new ApiError(409,'identity_already_registered');
 const u=await c.query(`INSERT INTO users(email,password_hash,account_type,status,email_verified_at,oidc_issuer,oidc_subject) VALUES($1,'!external-oidc-disabled','customer','active',now(),$2,$3) ON CONFLICT DO NOTHING RETURNING id`,[i.email!.trim().toLowerCase(),i.issuer,i.subject]);if(!u.rowCount)throw new ApiError(409,'identity_conflict');
 const id=u.rows[0].id;
 const p=await c.query(`INSERT INTO parties(user_id,party_number,first_name,display_name,status,kyc_status) VALUES($1,left(uuidv7()::text,30),$2,$3,'active','not_submitted') RETURNING id`,[id,req.body.firstName,req.body.displayName]);
 const roles=await c.query("INSERT INTO user_roles(user_id,role_id) SELECT $1,id FROM roles WHERE code='customer' AND is_active",[id]);if(roles.rowCount!==1)throw Error('customer role missing');
 await c.query("INSERT INTO audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES($1,'user','registration','party',$2)",[id,p.rows[0].id]);return {userId:id,partyId:p.rows[0].id};
 });return reply.code(201).send(result);
 });
 app.get('/api/v1/me',{schema:{security}},async req=>{const a=await actor(req,pool,verify);return {id:a.id,accountType:a.account_type,partyId:a.party_id,permissions:a.permissions}});
 app.get('/api/v1/me/party',{schema:{security}},async req=>{const a=await actor(req,pool,verify);permission(a,'profile.own');const p=customer(a);return (await pool.query('SELECT id,first_name,last_name,display_name,preferred_language,status,kyc_status,version FROM parties WHERE id=$1',[p])).rows[0]});
 app.patch<{Body:{displayName:string;version:number}}>('/api/v1/me/party',{schema:{security,body:body({displayName:str(200),version:{type:'integer',minimum:1}},['displayName','version'])}},async req=>{
 const a=await actor(req,pool,verify);permission(a,'profile.own');const p=customer(a);
 return tx(pool,async c=>{const r=await c.query('UPDATE parties SET display_name=$1,version=version+1,updated_at=now() WHERE id=$2 AND version=$3 RETURNING id,display_name,version',[req.body.displayName,p,req.body.version]);if(!r.rowCount)throw new ApiError(409,'stale_version');await c.query("INSERT INTO audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES($1,'user','profile.update','party',$2)",[a.id,p]);return r.rows[0]});
 });
 app.get('/api/v1/me/applications',{schema:{security}},async req=>{const a=await actor(req,pool,verify);permission(a,'application.submit');return {items:(await pool.query('SELECT id,application_type,status,current_revision,version FROM applications WHERE party_id=$1 ORDER BY created_at DESC LIMIT 100',[customer(a)])).rows}});
 app.post<{Body:{applicationType:string}}>('/api/v1/me/applications',{schema:{security,body:body({applicationType:{type:'string',enum:['identity_kyc','investor_registration','manager_registration','kyc_renewal']}},['applicationType'])}},async(req,reply)=>{
 const a=await actor(req,pool,verify);permission(a,'application.submit');const p=customer(a);
 return tx(pool,async c=>{const r=await c.query("INSERT INTO applications(application_number,party_id,application_type,status) VALUES(left(uuidv7()::text,30),$1,$2,'draft') ON CONFLICT DO NOTHING RETURNING id,status,version",[p,req.body.applicationType]);if(!r.rowCount)throw new ApiError(409,'open_application_exists');await c.query("INSERT INTO audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES($1,'user','application.create','application',$2)",[a.id,r.rows[0].id]);return reply.code(201).send(r.rows[0])});
 });
 app.get('/api/v1/me/documents',{schema:{security}},async req=>{const a=await actor(req,pool,verify);return {items:(await pool.query('SELECT id,document_type,status,created_at FROM documents WHERE owner_party_id=$1 ORDER BY created_at DESC LIMIT 100',[customer(a)])).rows}});
 app.get('/api/v1/staff/approvals',{schema:{security}},async req=>{const a=await actor(req,pool,verify);staff(a,'application.review');return {items:(await pool.query("SELECT r.id,r.subject_type,r.status,r.current_step_id,r.assigned_to,r.version FROM approval_requests r WHERE r.status='pending' AND (r.subject_type<>'listing_review' OR $2) AND common_can_review($1,r.current_step_id) AND (r.assigned_to IS NULL OR r.assigned_to=$1 OR common_is_owner($1)) ORDER BY r.requested_at LIMIT 100",[a.id,a.permissions.includes('listing.review')])).rows}});
 app.post<{Params:{id:string};Body:{action:string;assigneeId?:string;reason?:string;version:number}}>('/api/v1/staff/approvals/:id/actions',{schema:{security,params,body:body({action:{type:'string',enum:['assign','unassign']},assigneeId:uuid,reason:str(1000),version:{type:'integer',minimum:1}},['action','version'])}},async req=>{
 const a=await actor(req,pool,verify);staff(a,'application.review');
 if((req.body.action==='assign')!==Boolean(req.body.assigneeId))throw new ApiError(400,'invalid_assignment');
 return tx(pool,async c=>{const r=await c.query("SELECT * FROM approval_requests WHERE id=$1 FOR UPDATE",[req.params.id]);if(!r.rowCount)throw new ApiError(404,'not_found');const x=r.rows[0];if(x.subject_type==='listing_review')staff(a,'listing.review');if(x.version!==req.body.version||x.status!=='pending')throw new ApiError(409,'stale_version');const allowed=await c.query('SELECT common_can_review($1,$2) AS ok',[a.id,x.current_step_id]);if(!allowed.rows[0].ok)throw new ApiError(403,'forbidden');
 try{await c.query('INSERT INTO approval_actions(request_id,workflow_id,step_id,actor_id,action,assignee_id,reason) VALUES($1,$2,$3,$4,$5,$6,$7)',[x.id,x.workflow_id,x.current_step_id,a.id,req.body.action,req.body.assigneeId??null,req.body.reason??null])}catch(e){if((e as {code?:string}).code==='P0001')throw new ApiError(409,'assignment_rejected');throw e}
 return (await c.query('SELECT id,status,assigned_to,version FROM approval_requests WHERE id=$1',[x.id])).rows[0]});
 });
 app.get('/api/v1/staff/settings',{schema:{security}},async req=>{const a=await actor(req,pool,verify);staff(a,'settings.manage');return {items:(await pool.query('SELECT key,value,value_type,category,is_editable,version FROM system_settings ORDER BY key')).rows}});
 registerKycRoutes(app,pool,verify);
 registerKycAdmin(app,pool,verify);
 registerManager(app,pool,verify);
 registerListings(app,pool,verify);
 registerListingReview(app,pool,verify);
 registerWallet(app,pool,verify);
 registerFunding(app,pool,verify);
 registerTreasury(app,pool,verify);
 // No decisions or monetary endpoints until complete domain adapters are accepted.
 return app;
}
