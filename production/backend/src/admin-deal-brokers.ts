import type {FastifyInstance,FastifyReply,FastifyRequest} from 'fastify';
import type {Pool} from 'pg';
import {actor,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
import {adminListingResponses,apiErrorResponse} from './admin-read-contracts.js';
import {evidenceStore} from './kyc-evidence.js';
const string={type:'string'},nullableString={type:'string',nullable:true};
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const version={type:'integer',minimum:1,maximum:2147483647};
const cents={type:'string',pattern:'^[0-9]{1,18}$'},nullableCents={...cents,nullable:true};
const object=(properties:Record<string,unknown>,required=Object.keys(properties))=>({type:'object',properties,required,additionalProperties:false});
const response=(properties:Record<string,unknown>)=>({200:object(properties),...Object.fromEntries([400,401,403,404,409,422,429,500,503].map(s=>[s,apiErrorResponse]))});
const page=(item:Record<string,unknown>)=>response({items:{type:'array',items:object(item)},hasMore:{type:'boolean'},nextCursor:{...uuid,nullable:true}});
const timestamp={type:'string'},nullableTimestamp=nullableString,nullableUuid={...uuid,nullable:true},nullableInteger={type:'integer',nullable:true};
const total={type:'string',pattern:'^[0-9]{1,30}$'},flag={type:'boolean'},codes=(values:string[])=>({type:'array',items:{type:'string',enum:values}});
const directory=page({party_id:uuid,trading_name:nullableString,exposure_limit_cents:nullableCents,profile_version:version,role_status:string,role_version:version,
 party_number:string,display_name:string,email:string,registration_country_id:nullableUuid,kyc_status:string,exposure_used_cents:total,live_listing_count:{type:'integer'},approved_at:nullableTimestamp});
const profile=response({partyId:uuid,profileVersion:version,roleVersion:version,roleStatus:string,kycStatus:string,
 party:object({partyNumber:string,displayName:string,email:string,userStatus:string,nationalityId:nullableUuid,residenceCountryId:nullableUuid,kycVerifiedAt:nullableTimestamp,createdAt:timestamp,idExpiryDate:nullableString,idExpired:{type:'boolean'},idBlocksListings:{type:'boolean'}}),
 trading:object({name:nullableString,registrationCountryId:nullableUuid,registrationNumber:nullableString,activities:nullableString,yearsOfExperience:nullableInteger,previousShipmentCount:nullableInteger,approvedAt:nullableTimestamp}),
 exposure:object({limitCents:nullableCents,usedCents:total,availableCents:nullableCents}),
 listingCounts:{type:'object',additionalProperties:{type:'integer'}},
 restrictions:{type:'array',items:object({type:string,reason:string,effectiveFrom:timestamp,effectiveTo:nullableTimestamp})},
 actions:object({canSuspend:flag,suspendBlockers:codes(['open_listings','active_shareholder']),canReactivate:flag,
  reactivateBlockers:codes(['party_not_active','kyc_not_approved','country_restricted','no_exposure_limit','user_not_active','active_restriction'])})});
const documents=response({items:{type:'array',items:object({versionId:uuid,documentType:string,purpose:string,applicationNumber:string,revision:{type:'integer'},fileName:string,mimeType:string,sizeBytes:total,scanStatus:{type:'string',enum:['pending','clean','rejected']},uploadedBy:{type:'string',enum:['applicant','staff']},uploadedAt:timestamp})},hasMore:flag,nextCursor:nullableUuid});
const bankAccounts=page({id:uuid,bankName:string,bankCountryId:uuid,accountHolderName:string,lastFour:nullableString,status:string,isDefault:flag,isActive:flag,submittedAt:timestamp});
const applications=page({id:uuid,applicationNumber:string,applicationType:string,status:string,revision:{type:'integer'},submittedAt:nullableTimestamp,decidedAt:nullableTimestamp,decisionReason:nullableString});
const statusHistory=page({id:uuid,createdAt:timestamp,from:nullableString,to:nullableString,reason:nullableString,actorId:nullableUuid,actorName:nullableString});
const history=page({id:uuid,actor_id:uuid,created_at:string,kind:{type:'string',enum:['initial_approval','amendment']},previous_cents:nullableCents,new_cents:cents,profile_version:{...version,nullable:true},reason:nullableString,exposure_source:nullableString});
const changed=response({partyId:uuid,exposureLimitCents:cents,profileVersion:version,roleVersion:version});
const security=[{bearerAuth:[]}];
// Every tile can be null: "could not be computed" must not read as zero.
const count={type:'integer',nullable:true},whole={type:'integer'};
const tile=(properties:Record<string,unknown>)=>({...object(properties),nullable:true});
const overview=response({asOf:timestamp,brokers:tile({active:whole,suspended:whole,revoked:whole}),pendingRegistrations:count,pendingListingReviews:count,
 listingsByStatus:{type:'object',additionalProperties:{type:'integer'},nullable:true},activeDeals:tile({count:whole,targetCents:total,fundedCents:total}),
 exposure:tile({limitCents:total,usedCents:total}),brokerContributionsCents:{...total,nullable:true},lateShipments:count});
const querystring=object({cursor:uuid,limit:{type:'string',pattern:'^(?:[1-9]|[1-9][0-9]|100)$'}},[]);
const params=object({id:uuid});
const filters=object({cursor:uuid,limit:querystring.properties.limit,q:{type:'string',minLength:2,maxLength:100},
 status:{type:'string',enum:['active','suspended','revoked']},kycStatus:{type:'string',enum:['approved','pending','returned','rejected','expired']},countryId:uuid},[]);
const documentParams=object({id:uuid,versionId:uuid});
interface ListQuery extends PageQuery{q?:string;status?:string;kycStatus?:string;countryId?:string}
interface PageQuery{cursor?:string;limit?:string}
interface Exposure{profileVersion:number;roleVersion:number;exposureLimitCents:string;reason:string}
function mapError(e:unknown):never{
 const code=(e as {code?:string}).code;
 if(code==='42501')throw new ApiError(403,'forbidden');if(code==='P0002')throw new ApiError(404,'not_found');
 if(code==='40001'||code==='40P01'||code==='55P03')throw new ApiError(409,'stale_version');if(code==='22023')throw new ApiError(400,'invalid_request');if(code==='23514')throw new ApiError(422,'broker_lifecycle_blocked');throw e;
}
export function registerAdminDealBrokers(app:FastifyInstance,pool:Pool,verify:Verify){
 const store=evidenceStore();
 const staffActor=async(req:FastifyRequest,reply:FastifyReply)=>{const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'staff_required');reply.header('Cache-Control','no-store');return a;};
 app.get<{Querystring:ListQuery}>('/api/v1/staff/deal-brokers',{schema:{security,response:directory,querystring:filters}},async(req,reply)=>{
  const a=await staffActor(req,reply),f=req.query;
  try{return (await pool.query('SELECT public.owner_deal_broker_list($1,$2,$3,$4,$5,$6,$7) result',[a.id,f.cursor??null,Number(f.limit??100),f.q??null,f.status??null,f.kycStatus??null,f.countryId??null])).rows[0].result;}catch(e){return mapError(e);}
 });
 app.get('/api/v1/staff/deal-brokers/overview',{schema:{security,response:overview}},async(req,reply)=>{
  const a=await staffActor(req,reply);
  try{return (await pool.query('SELECT public.owner_deal_broker_overview($1) result',[a.id])).rows[0].result;}catch(e){return mapError(e);}
 });
 app.get<{Params:{id:string}}>('/api/v1/staff/deal-brokers/:id',{schema:{security,response:profile,params}},async(req,reply)=>{
  const a=await staffActor(req,reply);
  try{return (await pool.query('SELECT public.owner_deal_broker_profile($1,$2,$3) result',[a.id,req.params.id,req.id])).rows[0].result;}catch(e){return mapError(e);}
 });
 // Paged profile tabs share one shape: owner check and cursor live in the SQL function.
 for(const [path,fn,schema] of [['documents','owner_deal_broker_documents',documents],['bank-accounts','owner_deal_broker_bank_accounts',bankAccounts],
  ['applications','owner_deal_broker_applications',applications],['status-history','owner_deal_broker_status_history',statusHistory]] as const){
  app.get<{Params:{id:string};Querystring:PageQuery}>('/api/v1/staff/deal-brokers/:id/'+path,{schema:{security,response:schema,params,querystring}},async(req,reply)=>{
   const a=await staffActor(req,reply);
   try{return (await pool.query(`SELECT public.${fn}($1,$2,$3,$4) result`,[a.id,req.params.id,req.query.cursor??null,Number(req.query.limit??50)])).rows[0].result;}catch(e){return mapError(e);}
  });
 }
 app.get<{Params:{id:string;versionId:string}}>('/api/v1/staff/deal-brokers/:id/documents/:versionId',{schema:{security,response:adminListingResponses.binary,params:documentParams}},async(req,reply)=>{
  const a=await staffActor(req,reply);
  // The access is recorded and the bytes read in one transaction: a missing file leaves no "downloaded" record.
  const data=await tx(pool,async c=>{
   let v:{storage_key:string;encryption_key_id:string;sha256:string;mime_type:string};
   try{v=(await c.query('SELECT public.owner_deal_broker_document($1,$2,$3,$4) result',[a.id,req.params.id,req.params.versionId,req.id])).rows[0].result;}catch(e){return mapError(e);}
   if(!store?.read)throw new ApiError(503,'document_storage_unavailable');
   return {bytes:await store.read(v.storage_key,v.encryption_key_id,v.sha256.trim()),mime:v.mime_type};
  });
  return reply.header('Content-Disposition','attachment; filename="broker-evidence"').header('X-Content-Type-Options','nosniff').type(data.mime).send(data.bytes);
 });
 app.get<{Params:{id:string};Querystring:PageQuery}>('/api/v1/staff/deal-brokers/:id/exposure-history',{schema:{security,response:history,params,querystring}},async(req,reply)=>{
  const a=await staffActor(req,reply);
  try{return (await pool.query('SELECT public.owner_deal_broker_exposure_history($1,$2,$3,$4) result',[a.id,req.params.id,req.query.cursor??null,Number(req.query.limit??100)])).rows[0].result;}catch(e){return mapError(e);}
 });
 app.patch<{Params:{id:string};Body:Exposure}>('/api/v1/staff/deal-brokers/:id/exposure',{schema:{security,response:changed,params,body:object({profileVersion:version,roleVersion:version,exposureLimitCents:cents,reason:{type:'string',minLength:1,maxLength:1000}})}},async(req,reply)=>{
  const a=await staffActor(req,reply),b=req.body;
  if(!b.reason.trim()||!/[1-9]/.test(b.exposureLimitCents))throw new ApiError(400,'invalid_request');
  try{return await tx(pool,async c=>(await c.query('SELECT public.owner_deal_broker_exposure_change($1,$2,$3,$4,$5,$6) result',[a.id,req.params.id,b.profileVersion,b.roleVersion,b.exposureLimitCents,b.reason])).rows[0].result);}catch(e){return mapError(e);}
 });
 app.patch<{Params:{id:string};Body:{profileVersion:number;roleVersion:number;status:string;reason:string}}>('/api/v1/staff/deal-brokers/:id/status',{schema:{security,params,body:object({profileVersion:version,roleVersion:version,status:{type:'string',enum:['active','suspended']},reason:{type:'string',minLength:1,maxLength:1000}}),response:response({partyId:uuid,status:{type:'string',enum:['active','suspended']},profileVersion:version,roleVersion:version})}},async(req,reply)=>{
  const a=await staffActor(req,reply),b=req.body;
  if(!b.reason.trim())throw new ApiError(400,'invalid_request');
  try{return await tx(pool,async c=>(await c.query('SELECT public.owner_deal_broker_status($1,$2,$3,$4,$5,$6) result',[a.id,req.params.id,b.profileVersion,b.roleVersion,b.status,b.reason])).rows[0].result);}catch(e){return mapError(e);}
 });
}
