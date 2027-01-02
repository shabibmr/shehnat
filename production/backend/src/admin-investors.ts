import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,staff,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
import {evidenceStore,type EvidenceStore} from './kyc-evidence.js';
import {evidenceFilename,saveEvidence,uploadProjection,type Upload} from './kyc-routes.js';
import {apiErrorResponse} from './admin-read-contracts.js';
const string={type:'string'},text={type:'string',nullable:true},count={type:'string',pattern:'^[0-9]+$'},cents={type:'string',pattern:'^-?[0-9]+$'},bool={type:'boolean'};
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const object=(properties:Record<string,unknown>,required=Object.keys(properties))=>({type:'object',properties,required,additionalProperties:false});
// NULL means the actor lacks the permission for that group, never that it is empty.
const maybe=(schema:Record<string,unknown>)=>({...schema,nullable:true});
const list=(properties:Record<string,unknown>)=>({type:'array',items:object(properties)});
const response=(properties:Record<string,unknown>)=>({200:object(properties),...Object.fromEntries([400,401,403,404,500,503].map(s=>[s,apiErrorResponse]))});
const hub=response({total:count,suspended:count,kycStatuses:{type:'object',additionalProperties:count},idExpiring:count,idExpired:count,
 money:maybe(object({walletBalanceCents:cents,investedCents:cents,withdrawalCount:count,withdrawalCents:cents})),asOf:string});
const directory=response({items:list({partyId:uuid,partyNumber:string,displayName:string,email:string,status:string,kycStatus:string,idExpiryDate:text,dealBroker:bool,createdAt:string}),
 hasMore:bool,nextCursor:maybe(uuid)});
const profile=response({partyId:uuid,
 account:object({partyNumber:string,displayName:string,email:string,emailVerifiedAt:text,loginStatus:string,status:string,kycStatus:string,kycVerifiedAt:text,idExpiryDate:text,
  preferredLanguage:string,createdAt:string,activeRestrictions:{type:'integer'},roles:list({role:string,status:string})}),
 identity:maybe(object({firstName:text,middleName:text,lastName:text,dateOfBirth:text,nationality:text,residence:text,occupation:text,sourceOfFunds:text,
  mobile:maybe(object({value:string,verifiedAt:text})),address:maybe(object({line1:string,line2:text,city:string,region:text,postalCode:text,country:string}))})),
 applications:maybe(list({id:uuid,applicationNumber:string,type:string,status:string,revision:{type:'integer'},submittedAt:text,createdAt:string,decisionReason:text,idExpiryDate:text,pendingRequestId:maybe(uuid)})),
 documents:maybe(list({id:uuid,type:string,status:string,createdAt:string,scanStatus:text,uploadedByStaff:text})),
 bankAccounts:maybe(list({id:uuid,bankName:string,country:string,lastFour:text,status:string,isDefault:bool,createdAt:string})),
 money:maybe(object({walletBalanceCents:cents,investedCents:cents}))});
// Write routes also refuse a duplicate, a stale version or a closed state.
const command=(status:number,properties:Record<string,unknown>)=>({[status]:object(properties),...Object.fromEntries([400,401,403,404,409,422,500,503].map(s=>[s,apiErrorResponse]))});
const preparation=response({partyId:uuid,version:{type:'integer'},displayName:string,email:string,signedIn:bool,
 state:{type:'string',enum:['first_kyc','renewal','under_review','rejected','renewals_off','inactive']},
 details:maybe(object({firstName:string,lastName:text,dateOfBirth:text,nationalityId:text,residenceId:text,occupation:text,sourceOfFunds:text,mobile:text,
  address:maybe(object({line1:string,line2:text,city:string,region:text,postalCode:text}))}))});
const str=(maxLength:number)=>({type:'string',minLength:1,maxLength});
const detailsBody=object({version:{type:'integer',minimum:1},firstName:str(100),lastName:str(100),dateOfBirth:{type:'string',pattern:'^[0-9]{4}-[0-9]{2}-[0-9]{2}$'},
 nationalityId:uuid,residenceId:uuid,occupation:str(200),sourceOfFunds:str(200),mobile:{type:'string',pattern:'^[+][1-9][0-9]{7,14}$'},
 address:object({line1:str(250),line2:str(250),city:str(100),region:str(100),postalCode:str(20)},['line1','city'])},['version','firstName']);
const security=[{bearerAuth:[]}];
const querystring=object({search:{type:'string',maxLength:200},status:{type:'string',enum:['active','suspended','closed']},
 kyc:{type:'string',enum:['not_submitted','pending','approved','returned','rejected','expired']},expiry:{type:'string',enum:['expiring','expired']},
 cursor:uuid,limit:{type:'string',pattern:'^(?:[1-9]|[1-9][0-9]|100)$'}},[]);
const groups={type:'string',enum:['deposit','withdrawal','investment','refund','payout','other']},day={type:'string',pattern:'^[0-9]{4}-[0-9]{2}-[0-9]{2}$'},integer={type:'integer'};
const deal=maybe(object({id:uuid,number:string,name:string}));
const investments=response({asOf:string,totals:object({dealCount:count,investedCents:cents,refundedCents:cents,openCents:cents,paidOutCents:cents,resultCents:cents}),
 items:list({listingId:uuid,listingNumber:string,name:string,status:string,brokerName:string,contributionCount:integer,investedCents:cents,refundedCents:cents,openCents:cents,estimatedProfitCents:maybe(cents),
  paidOutCents:maybe(cents),resultCents:maybe(cents),settledAt:text,stage:integer,stageName:text,expectedEndAt:text,late:bool,shipments:list({number:string,name:text,stageName:text})})});
const transactions=response({items:list({transactionId:uuid,postedAt:string,kind:string,group:groups,amountCents:cents,balanceAfterCents:cents,reversal:bool,deal}),
 totals:object({count,inCents:cents,outCents:cents}),nextCursor:maybe(uuid)});
const transaction=response({transactionId:uuid,postedAt:string,kind:string,group:groups,amountCents:cents,balanceAfterCents:cents,reversesTransactionId:maybe(uuid),reversedByTransactionId:maybe(uuid),deal,postedBy:text,postedByInvestor:bool,
 lines:list({account:string,amountCents:cents}),deposit:maybe(object({bankReference:string,payerName:string,receivedOn:string,receivingAccount:string})),
 withdrawal:maybe(object({status:string,bankName:text,lastFour:text,bankReference:text,sentOn:text})),result:maybe(object({capitalCents:cents,profitLossCents:cents,payoutCents:cents}))});
const wallet=response({asOf:string,partyNumber:string,displayName:string,walletBalanceCents:cents,heldCents:cents,checks:list({group:groups,recordedCents:maybe(cents),postedCents:cents,matches:bool}),
 requests:list({id:uuid,type:{type:'string',enum:['deposit','withdrawal']},amountCents:cents,status:string,createdAt:string,reference:text,reason:text})});
const statement=response({asOf:string,from:string,to:string,partyNumber:string,displayName:string,openingCents:cents,closingCents:cents,groups:list({group:groups,count,inCents:cents,outCents:cents}),
 dealTotals:object({investedCents:cents,refundedCents:cents,paidOutCents:cents,resultCents:cents}),
 deals:list({listingId:uuid,listingNumber:string,name:string,investedCents:cents,refundedCents:cents,paidOutCents:cents,resultCents:cents})});
interface MoneyQuery{from?:string;to?:string;group?:string;listing?:string;cursor?:string;limit?:string}
interface Query{search?:string;status?:string;kyc?:string;expiry?:string;cursor?:string;limit?:string}
function mapError(e:unknown):never{
 const code=(e as {code?:string}).code;
 if(code==='42501')throw new ApiError(403,'forbidden');if(code==='P0002')throw new ApiError(404,'not_found');if(code==='22023'||code==='22007'||code==='22008')throw new ApiError(400,'invalid_request');
 if(code==='23505')throw new ApiError(409,'email_in_use');if(code==='40001')throw new ApiError(409,'stale_version');
 if(code==='23514')throw new ApiError(422,(e as Error).message==='kyc_preparation_closed'?'kyc_preparation_closed':'kyc_eligibility_failed');throw e;
}
export function registerAdminInvestors(app:FastifyInstance,pool:Pool,verify:Verify,store:EvidenceStore|undefined=evidenceStore()){
 app.get('/api/v1/staff/investors/hub',{schema:{security,response:hub}},async(req,reply)=>{
  const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'staff_required');reply.header('Cache-Control','no-store');
  try{return (await pool.query('SELECT public.staff_investor_hub($1) result',[a.id])).rows[0].result;}catch(e){return mapError(e);}
 });
 app.get<{Querystring:Query}>('/api/v1/staff/investors',{schema:{security,response:directory,querystring}},async(req,reply)=>{
  const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'staff_required');reply.header('Cache-Control','no-store');const q=req.query;
  try{return (await pool.query('SELECT public.staff_investor_directory($1,$2,$3,$4,$5,$6,$7) result',[a.id,q.search??null,q.status??null,q.kyc??null,q.expiry??null,q.cursor??null,Number(q.limit??50)])).rows[0].result;}catch(e){return mapError(e);}
 });
 app.get<{Params:{id:string}}>('/api/v1/staff/investors/:id',{schema:{security,response:profile,params:object({id:uuid})}},async(req,reply)=>{
  const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'staff_required');reply.header('Cache-Control','no-store');
  try{return (await pool.query('SELECT public.staff_investor_profile($1,$2) result',[a.id,req.params.id])).rows[0].result;}catch(e){return mapError(e);}
 });
 // The account has no login until its owner signs in with this verified email (auth/register links it).
 app.post<{Body:{email:string;firstName:string;displayName:string}}>('/api/v1/staff/investors',{schema:{security,response:command(201,{partyId:uuid}),body:object({email:{type:'string',minLength:3,maxLength:254},firstName:str(100),displayName:str(200)})}},async(req,reply)=>{
  const a=await actor(req,pool,verify);staff(a,'application.review');reply.header('Cache-Control','no-store');const b=req.body;
  try{const result=await tx(pool,async c=>(await c.query('SELECT public.staff_create_investor($1,$2,$3,$4) result',[a.id,b.email,b.firstName,b.displayName])).rows[0].result);return reply.code(201).send(result);}catch(e){return mapError(e);}
 });
 app.get<{Params:{id:string}}>('/api/v1/staff/investors/:id/kyc-preparation',{schema:{security,response:preparation,params:object({id:uuid})}},async(req,reply)=>{
  const a=await actor(req,pool,verify);staff(a,'application.review');reply.header('Cache-Control','no-store');
  try{return (await pool.query('SELECT public.staff_read_kyc_preparation($1,$2) result',[a.id,req.params.id])).rows[0].result;}catch(e){return mapError(e);}
 });
 app.post<{Params:{id:string};Body:{version:number}&Record<string,unknown>}>('/api/v1/staff/investors/:id/kyc-details',{schema:{security,response:command(200,{version:{type:'integer'}}),params:object({id:uuid}),body:detailsBody}},async(req,reply)=>{
  const a=await actor(req,pool,verify);staff(a,'application.review');reply.header('Cache-Control','no-store');const {version,...details}=req.body;
  try{return await tx(pool,async c=>(await c.query('SELECT public.staff_save_kyc_details($1,$2,$3,$4::jsonb) result',[a.id,req.params.id,version,JSON.stringify(details)])).rows[0].result);}catch(e){return mapError(e);}
 });
 app.post<{Params:{id:string};Body:Upload}>('/api/v1/staff/investors/:id/kyc-documents',{bodyLimit:7100000,config:{rateLimit:{max:8,timeWindow:'1 minute'}},schema:{security,response:command(201,{documentId:uuid,documentVersionId:uuid,scanStatus:string}),params:object({id:uuid}),
  body:object({documentType:{type:'string',enum:['photo_id','proof_of_address']},mimeType:{type:'string',enum:['application/pdf','image/jpeg','image/png']},filename:str(200),base64:str(6990508)})}},async(req,reply)=>{
  const a=await actor(req,pool,verify);staff(a,'application.review');reply.header('Cache-Control','no-store');const b=req.body;
  const {data,saved}=await saveEvidence(store,b);
  try{const result=await tx(pool,async c=>uploadProjection(await c.query('SELECT public.staff_kyc_upload_evidence($1,$2,$3,$4,$5,$6,$7,$8,$9) result',[a.id,req.params.id,b.documentType,evidenceFilename(b.filename),b.mimeType,data.length,saved.sha256,saved.storageKey,saved.keyId])));return reply.code(201).send(result);}catch(e){return mapError(e);}
 });
 // One investor's money: read-only, for staff who manage money.
 const money=async(req:Parameters<typeof actor>[0],reply:{header(name:string,value:string):unknown},sql:string,values:unknown[])=>{
  const a=await actor(req,pool,verify);staff(a,'treasury.manage');reply.header('Cache-Control','no-store');
  try{return (await pool.query(sql,[a.id,...values])).rows[0].result;}catch(e){return mapError(e);}
 };
 app.get<{Params:{id:string}}>('/api/v1/staff/investors/:id/investments',{schema:{security,response:investments,params:object({id:uuid})}},async(req,reply)=>
  money(req,reply,'SELECT public.staff_investor_investments($1,$2) result',[req.params.id]));
 app.get<{Params:{id:string}}>('/api/v1/staff/investors/:id/wallet',{schema:{security,response:wallet,params:object({id:uuid})}},async(req,reply)=>
  money(req,reply,'SELECT public.staff_investor_wallet($1,$2) result',[req.params.id]));
 app.get<{Params:{id:string};Querystring:MoneyQuery}>('/api/v1/staff/investors/:id/transactions',{schema:{security,response:transactions,params:object({id:uuid}),
  querystring:object({from:day,to:day,group:groups,listing:uuid,cursor:uuid,limit:{type:'string',pattern:'^(?:[1-9]|[1-9][0-9]|100)$'}},[])}},async(req,reply)=>{
  const q=req.query;return money(req,reply,'SELECT public.staff_investor_transactions($1,$2,$3,$4,$5,$6,$7,$8) result',[req.params.id,q.from??null,q.to??null,q.group??null,q.listing??null,q.cursor??null,Number(q.limit??50)]);
 });
 app.get<{Params:{id:string;transactionId:string}}>('/api/v1/staff/investors/:id/transactions/:transactionId',{schema:{security,response:transaction,params:object({id:uuid,transactionId:uuid})}},async(req,reply)=>
  money(req,reply,'SELECT public.staff_investor_transaction($1,$2,$3) result',[req.params.id,req.params.transactionId]));
 app.get<{Params:{id:string};Querystring:{from:string;to:string}}>('/api/v1/staff/investors/:id/statement',{schema:{security,response:statement,params:object({id:uuid}),querystring:object({from:day,to:day})}},async(req,reply)=>
  money(req,reply,'SELECT public.staff_investor_statement($1,$2,$3,$4) result',[req.params.id,req.query.from,req.query.to]));
}
