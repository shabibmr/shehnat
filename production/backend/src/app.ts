import {createReadinessProbe} from './readiness-probe.js';
import {registerRequestTelemetry} from './request-telemetry.js';
import {registerLegalConsent} from './legal-consent.js';
import {registerStaffApplicationComments} from './staff-application-comments.js';
import {registerApplicationComments} from './application-comments.js';
import {registerSettlementDiagnostics} from './settlement-diagnostic-routes.js';
import {registerAdminDeals} from './admin-deals.js';
import {registerTreasuryExportJobs} from './treasury-export-jobs.js';
import {registerOperationalActivityReports} from './operational-activity-reports.js';
import {registerFinancialActivityReports} from './financial-activity-report.js';
import {registerListingActivityReport} from './listing-activity-report.js';
import {registerFinancialReporting} from './financial-reporting.js';
import {registerDomainReporting} from './domain-reporting.js';
import {registerManagementReporting} from './management-reporting.js';
import {adminRemainingResponses} from './admin-read-contracts.js';
import {randomUUID} from 'node:crypto';
import {adminReviewResponses} from './admin-read-contracts.js';
import {adminReadResponses,adminDomainResponses} from './admin-read-contracts.js';
import {registerMasterData} from './master-data.js';
import {registerConfigurationProposals} from './configuration-proposal-routes.js';
import {registerConfigurationTemplates} from './configuration-template-routes.js';
import {registerInvestorRead} from './investor-read.js';
import {registerEquity} from './equity.js';
import {registerNotifications} from './notifications.js';
import {registerPush} from './push.js';
import Fastify from 'fastify';
import swagger from '@fastify/swagger';
import swaggerUi from '@fastify/swagger-ui';
import helmet from '@fastify/helmet';
import rateLimit from '@fastify/rate-limit';
import type {Pool} from 'pg';
import type {Config} from './config.js';
import {actor,identity,permission,customer,staff,verifier,registrationEligibility,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
import {registerKycRoutes} from './kyc-routes.js';
import {registerKycAdmin} from './kyc-admin.js';
import {registerManager} from './manager.js';
import {registerListings} from './listings.js';
import {registerListingReview} from './listing-review.js';
import {registerWallet} from './wallet.js';
import {registerInvestorFunding} from './investor-funding.js';
import {registerBankAccounts} from './bank-accounts.js';
import {registerManualTopups} from './manual-topups.js';
import {registerManualPayouts} from './manual-payouts.js';
import {registerShipmentExecution} from './shipment-execution.js';
import {registerExpenses} from './expenses.js';
import {registerSales} from './sales.js';
import {registerProceeds} from './proceeds.js';
import {registerOverrun} from './overrun.js';
import {registerFinancialCommandOutcomes} from './financial-command-outcome-routes.js';
import {registerAmendments} from './amendments.js';
import {registerFunding} from './funding.js';
import {registerAdminBatch2ReadModels} from './admin-batch2-read-models.js';
import {registerTreasury} from './treasury.js';
import {registerAdminIam} from './admin-iam.js';
import type {StaffLogins} from './firebase-accounts.js';
import {registerAdminQueue} from './admin-queue.js';
import {registerAdminDealBrokers} from './admin-deal-brokers.js';
import {registerAdminInvestors} from './admin-investors.js';
import {registerAdminBrokerRegistrations} from './admin-broker-registrations.js';
import {registerStaffInvestments} from './staff-investments.js';
import {registerStaffExports} from './staff-exports.js';
import {registerAdminAuditInbox} from './admin-audit-inbox.js';
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const str=(max:number)=>({type:'string',minLength:1,maxLength:max,pattern:'\\S'});
const body=(properties:Record<string,unknown>,required:string[])=>({type:'object',additionalProperties:false,properties,required});
const security=[{bearerAuth:[]}];
const params={type:'object',required:['id'],properties:{id:uuid}};
export async function buildApp(config:Config,pool:Pool,verify:Verify=verifier(config),logins?:StaffLogins){
 const app=Fastify({disableRequestLogging:true,genReqId:()=>randomUUID(),requestIdHeader:false,logger:{redact:['req.headers.authorization','req.headers.cookie']},bodyLimit:1024*1024,trustProxy:(_address:string,hop:number)=>hop<(config.trustProxyHops??0),ajv:{customOptions:{removeAdditional:false,coerceTypes:false}}});
 registerRequestTelemetry(app);
 await app.register(helmet);await app.register(rateLimit,{max:100,timeWindow:'1 minute'});
 await app.register(swagger,{openapi:{info:{title:'SHEHNAT API',version:'0.1.0'},components:{securitySchemes:{bearerAuth:{type:'http',scheme:'bearer',bearerFormat:'JWT'}}}}});
 app.addHook('onRequest',async(req,reply)=>{reply.header('X-Request-ID',req.id)});
 if(config.swagger)await app.register(swaggerUi,{routePrefix:'/documentation'});
 app.setErrorHandler((e,req,reply)=>{
  const {validation,statusCode,code,name,stack}=e as {validation?:unknown;statusCode?:number;code?:string;name?:string;stack?:string};
  // 22021/22P05: text PostgreSQL cannot store; 22003: number out of range.
  const status=e instanceof ApiError?e.statusCode:validation||['22021','22P05','22003'].includes(code??'')?400:statusCode&&statusCode>=400&&statusCode<500?statusCode:500;
  // Stack frames only: database messages can repeat submitted values.
  if(status===500)req.log.error({code:'internal_error',errorName:name,errorCode:code,stack:stack?.split('\n').filter(l=>l.trimStart().startsWith('at ')).join('\n')},'request failed');
  const publicCode=e instanceof ApiError?e.code:status===413?'payload_too_large':status===415?'unsupported_media_type':status===429?'rate_limited':status<500?'invalid_request':'internal_error';
  void reply.code(status).send({code:publicCode,requestId:req.id});
 });
 app.get('/health/live',{config:{rateLimit:false}},async()=>({status:'ok'}));
 const readiness=createReadinessProbe(pool);
 app.addHook('onClose',async()=>readiness.stop());
 app.get('/health/ready',{config:{rateLimit:false}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');
  if(!await readiness.check())throw new ApiError(503,'service_unavailable');
  return {status:'ok'};
 });
 app.get('/api/v1/meta/countries',{schema:{response:adminReadResponses.countries}},async()=>({items:(await pool.query('SELECT id,iso2,iso3,name,phone_code FROM countries WHERE is_active ORDER BY name')).rows}));
 app.get('/api/v1/meta/categories',{schema:{response:adminReadResponses.categories}},async()=>({items:(await pool.query('SELECT id,code,name,parent_id FROM product_categories WHERE is_active ORDER BY sort_order,name')).rows}));
 app.post<{Body:{firstName:string;displayName:string}}>('/api/v1/auth/register',{schema:{security,body:body({firstName:str(100),displayName:str(200)},['firstName','displayName'])},config:{rateLimit:{max:10,timeWindow:'1 minute'}}},async(req,reply)=>{
 const i=await identity(req,verify);if(!i.emailVerified||!i.email||i.email.length>254||!i.email.includes('@'))throw new ApiError(403,'verified_email_required');
 const result=await tx(pool,async c=>{
 try{return (await c.query('SELECT public.iam_register_customer($1,$2,$3,$4,$5) result',[i.issuer,i.subject,i.email,req.body.firstName,req.body.displayName])).rows[0].result}
 catch(e){const code=(e as {code?:string}).code;if(code==='23505')throw new ApiError(409,'identity_conflict');if(code==='P0001')throw new ApiError(400,'invalid_request');throw e}
 });return reply.code(201).send(result);
 });
 app.get('/api/v1/auth/registration-eligibility',{schema:{security}},async(req,reply)=>{reply.header('Cache-Control','no-store');return registrationEligibility(req,pool,verify)});
 app.get('/api/v1/me',{schema:{security,response:adminReadResponses.me}},async req=>{const a=await actor(req,pool,verify);return {id:a.id,accountType:a.account_type,partyId:a.party_id,permissions:a.permissions,canReopenRegistrations:a.account_type==='staff'&&a.permissions.includes('application.approve')?Boolean((await pool.query('SELECT public.staff_is_registration_owner($1) result',[a.id])).rows[0].result):false}});
 app.get('/api/v1/me/party',{schema:{security}},async (req,reply)=>{reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);permission(a,'profile.own');const p=customer(a);return (await pool.query('SELECT id,first_name,last_name,display_name,preferred_language,status,kyc_status,version,public.investor_equity_eligible($2) AS equity_eligible FROM parties WHERE id=$1',[p,a.id])).rows[0]});
 app.patch<{Body:{displayName:string;version:number}}>('/api/v1/me/party',{schema:{security,body:body({displayName:str(200),version:{type:'integer',minimum:1}},['displayName','version'])}},async req=>{
 const a=await actor(req,pool,verify);permission(a,'profile.own');customer(a);
 return tx(pool,async c=>{try{return (await c.query('SELECT public.iam_update_own_display_name($1,$2,$3) result',[a.id,req.body.version,req.body.displayName])).rows[0].result}catch(e){const code=(e as {code?:string}).code;if(code==='P0001')throw new ApiError(409,'stale_version');if(code==='42501')throw new ApiError(403,'forbidden');if(code==='22023')throw new ApiError(400,'invalid_profile');throw e}});

 });
 app.get('/api/v1/me/applications',{schema:{security}},async req=>{const a=await actor(req,pool,verify);permission(a,'application.submit');customer(a);return {items:(await pool.query('SELECT public.own_registration_states($1) result',[a.id])).rows[0].result}});
 app.post<{Body:{applicationType:string}}>('/api/v1/me/applications',{schema:{security,body:body({applicationType:{type:'string',enum:['identity_kyc','investor_registration','manager_registration','kyc_renewal']}},['applicationType'])}},async(req,reply)=>{
 const a=await actor(req,pool,verify);permission(a,'application.submit');customer(a);
 const result=await tx(pool,async c=>{try{const r=await c.query('SELECT public.iam_create_draft_application($1,$2) result',[a.id,req.body.applicationType]);return r.rows[0].result}catch(e){const code=(e as {code?:string}).code;if(code==='23505')throw new ApiError(409,'open_application_exists');if(code==='42501')throw new ApiError(403,'forbidden');if(code==='22023')throw new ApiError(400,'invalid_request');throw e}});
 // A successful response must never precede the transaction commit.
 return reply.code(201).send(result);
 });
 app.get('/api/v1/me/documents',{schema:{security}},async req=>{const a=await actor(req,pool,verify);return {items:(await pool.query('SELECT id,document_type,status,created_at FROM documents WHERE owner_party_id=$1 ORDER BY created_at DESC LIMIT 100',[customer(a)])).rows}});
 app.get('/api/v1/staff/approvals',{schema:{security,response:adminReadResponses.approvals}},async req=>{const a=await actor(req,pool,verify);staff(a,'application.review');try{const items=(await pool.query('SELECT public.staff_approval_queue($1) result',[a.id])).rows[0].result;return {items:items.map(({requested_at,...item}:Record<string,unknown>)=>item)}}catch(e){if((e as {code?:string}).code==='42501')throw new ApiError(403,'forbidden');throw e}});
 app.get<{Params:{id:string}}>('/api/v1/staff/approvals/:id/reviewers',{schema:{security,params,response:adminReadResponses.reviewers}},async(req,reply)=>{
 const a=await actor(req,pool,verify);staff(a,'application.review');reply.header('Cache-Control','no-store');
 try{return (await pool.query('SELECT public.staff_eligible_reviewers($1,$2) result',[a.id,req.params.id])).rows[0].result}catch(e){if((e as {code?:string}).code==='42501')throw new ApiError(403,'forbidden');throw e}
 });
 app.post<{Params:{id:string};Body:{action:string;assigneeId?:string;reason?:string;version:number}}>('/api/v1/staff/approvals/:id/actions',{schema:{security,response:adminDomainResponses.assignment,params,body:body({action:{type:'string',enum:['assign','unassign']},assigneeId:uuid,reason:str(1000),version:{type:'integer',minimum:1}},['action','version'])}},async req=>{
 const a=await actor(req,pool,verify);staff(a,'application.review');
 if((req.body.action==='assign')!==Boolean(req.body.assigneeId))throw new ApiError(400,'invalid_assignment');
 return tx(pool,async c=>{try{return (await c.query('SELECT public.approval_assign_request($1,$2,$3,$4,$5,$6) result',[a.id,req.params.id,req.body.version,req.body.action,req.body.assigneeId??null,req.body.reason??null])).rows[0].result}catch(e){const code=(e as {code?:string}).code;if(code==='P0002')throw new ApiError(404,'not_found');if(code==='42501')throw new ApiError(403,'forbidden');if(code==='22023')throw new ApiError(400,'invalid_assignment');if(code==='P0001')throw new ApiError(409,'assignment_rejected');throw e}});

 });
 app.get('/api/v1/staff/registrations/rejected',{schema:{security,response:adminReadResponses.rejectedRegistrations}},async req=>{
 const a=await actor(req,pool,verify);staff(a,'application.approve');
 try{return {items:(await pool.query('SELECT public.staff_rejected_registrations($1) result',[a.id])).rows[0].result}}catch(e){if((e as {code?:string}).code==='42501')throw new ApiError(403,'owner_required');throw e}
 });
 app.post<{Params:{id:string};Body:{version:number;reason:string}}>('/api/v1/staff/registrations/:id/reopen',{schema:{security,response:adminDomainResponses.reopen,params,body:body({version:{type:'integer',minimum:1},reason:str(1000)},['version','reason'])}},async req=>{
 const a=await actor(req,pool,verify);staff(a,'application.approve');
 return tx(pool,async c=>{try{return (await c.query('SELECT public.registration_reopen($1,$2,$3,$4) result',[a.id,req.params.id,req.body.version,req.body.reason])).rows[0].result}catch(e){const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'owner_required');if(code==='P0002')throw new ApiError(404,'not_found');if(code==='22023')throw new ApiError(400,'invalid_reopen');if(code==='40001')throw new ApiError(409,'invalid_application_state');throw e}});
 });
 app.get<{Querystring:{offset?:string}}>('/api/v1/staff/shareholder-candidates',{schema:{security,response:adminReviewResponses.candidates,querystring:body({offset:{type:'string',pattern:'^[0-9]{1,6}$'}},[])}},async(req,reply)=>{
 const a=await actor(req,pool,verify);staff(a,'settings.manage');reply.header('Cache-Control','no-store');
 try{return (await pool.query('SELECT public.staff_shareholder_candidates($1,$2) result',[a.id,Number(req.query.offset??0)])).rows[0].result}catch(e){const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'owner_required');if(code==='22023')throw new ApiError(400,'invalid_request');throw e}
 });
 app.patch<{Params:{id:string};Body:{version:number;active:boolean;reason:string}}>('/api/v1/staff/shareholders/:id',{schema:{security,response:adminReviewResponses.shareholderSave,params,body:body({version:{type:'integer',minimum:0,maximum:2147483647},active:{type:'boolean'},reason:str(1000)},['version','active','reason'])}},async req=>{
 const a=await actor(req,pool,verify);staff(a,'settings.manage');const b=req.body;
 return tx(pool,async c=>{try{return (await c.query('SELECT public.owner_set_shareholder($1,$2,$3,$4,$5) result',[a.id,req.params.id,b.version,b.active,b.reason])).rows[0].result}catch(e){const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'owner_required');if(code==='40001')throw new ApiError(409,'stale_version');if(code==='P0002')throw new ApiError(404,'not_found');if(code==='22023')throw new ApiError(400,'invalid_shareholder');if(code==='23514')throw new ApiError(422,'shareholder_not_eligible');throw e}});
 });
 app.get('/api/v1/staff/settings',{schema:{security,response:adminRemainingResponses.settings}},async req=>{const a=await actor(req,pool,verify);staff(a,'settings.manage');return {items:(await pool.query('SELECT key,value,value_type,category,is_editable,version FROM system_settings ORDER BY key')).rows}});
 registerKycRoutes(app,pool,verify);
 registerKycAdmin(app,pool,verify);
 registerManager(app,pool,verify);
 registerMasterData(app,pool,verify);
 registerConfigurationProposals(app,pool,verify);
 registerConfigurationTemplates(app,pool,verify);
 registerListings(app,pool,verify);
 registerListingReview(app,pool,verify);
 registerWallet(app,pool,verify);
 registerInvestorFunding(app,pool,verify);
 registerBankAccounts(app,pool,verify);
 registerManualTopups(app,pool,verify);registerManualPayouts(app,pool,verify);
 registerFunding(app,pool,verify);
 registerAdminBatch2ReadModels(app,pool,verify);
 registerExpenses(app,pool,verify);
 registerSales(app,pool,verify);
 registerProceeds(app,pool,verify);
 registerOverrun(app,pool,verify);
 registerFinancialCommandOutcomes(app,pool,verify);
 registerAmendments(app,pool,verify);
 registerShipmentExecution(app,pool,verify);
 registerInvestorRead(app,pool,verify);
 registerEquity(app,pool,verify);
 registerNotifications(app,pool,verify);
 registerPush(app,pool,verify);
 registerTreasury(app,pool,verify);
 registerAdminIam(app,pool,verify,config.issuer,logins);
 registerAdminQueue(app,pool,verify);
 registerAdminDealBrokers(app,pool,verify);registerAdminBrokerRegistrations(app,pool,verify);
 registerAdminInvestors(app,pool,verify);registerStaffInvestments(app,pool,verify);registerStaffExports(app,pool,verify);
 registerAdminAuditInbox(app,pool,verify);
 registerSettlementDiagnostics(app,pool,verify);
 registerAdminDeals(app,pool,verify);
 registerManagementReporting(app,pool,verify);
 registerDomainReporting(app,pool,verify);
 registerFinancialReporting(app,pool,verify);
 registerListingActivityReport(app,pool,verify);
 registerFinancialActivityReports(app,pool,verify);
 registerOperationalActivityReports(app,pool,verify);
 registerTreasuryExportJobs(app,pool,verify);
 // No decisions or monetary endpoints until complete domain adapters are accepted.
 registerLegalConsent(app,pool,verify);
 registerApplicationComments(app,pool,verify);
 registerStaffApplicationComments(app,pool,verify);
 return app;
}
