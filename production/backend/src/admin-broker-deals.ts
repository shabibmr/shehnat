import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,ApiError,type Verify} from './auth.js';
import {apiErrorResponse} from './admin-read-contracts.js';

// Owner lists across all Deal Brokers (migration 254). The database checks the
// owner, filters and pages; this layer only validates and describes the wire.
const string={type:'string'},nullableString={type:'string',nullable:true},boolean={type:'boolean'};
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const cents={type:'string',pattern:'^[0-9]{1,30}$'},count={type:'integer',minimum:0};
const object=(properties:Record<string,unknown>,required=Object.keys(properties))=>({type:'object',properties,required,additionalProperties:false});
const page=(item:Record<string,unknown>)=>({200:object({items:{type:'array',items:object(item)},hasMore:boolean,nextCursor:{...uuid,nullable:true}}),
 ...Object.fromEntries([400,401,403,404,409,422,429,500,503].map(s=>[s,apiErrorResponse]))});
const listing={id:uuid,listingNumber:string,name:string,brokerId:uuid,brokerName:string};
const opportunities=page({...listing,categoryId:uuid,originCountryId:uuid,destinationCountryId:uuid,status:string,
 fundingTargetCents:cents,expectedSaleCents:cents,cycleDays:count,submittedAt:nullableString,canOpen:boolean});
const deals=page({...listing,status:{type:'string',enum:['approved','live']},targetCents:cents,fundedCents:cents,remainingCents:cents,fundedPercent:count,
 brokerCents:cents,investorCents:cents,treasuryCents:cents,liveAt:nullableString,canOpen:boolean});
const shipments=page({id:uuid,shipmentNumber:count,shipmentName:string,listingId:uuid,listingNumber:string,listingName:string,brokerId:uuid,brokerName:string,
 originCountryId:uuid,destinationCountryId:uuid,stageNo:count,stageName:nullableString,currentStep:nullableString,plannedAt:nullableString,late:boolean,
 awaitingVerification:count,expensesAwaiting:count,changesAwaiting:count,canOpen:boolean});
const text={type:'string',minLength:2,maxLength:100};
const shared={cursor:uuid,limit:{type:'string',pattern:'^(?:[1-9]|[1-9][0-9]|100)$'},brokerId:uuid,broker:text};
interface Shared{cursor?:string;limit?:string;brokerId?:string;broker?:string}
interface Opportunities extends Shared{status?:string;categoryId?:string;originCountryId?:string;destinationCountryId?:string;q?:string}
interface Deals extends Shared{funding?:string}
interface Shipments extends Shared{stage?:string;lateOnly?:string}
const security=[{bearerAuth:[]}];

export function registerAdminBrokerDeals(app:FastifyInstance,pool:Pool,verify:Verify){
 const list=<Q extends Shared>(path:string,filters:Record<string,unknown>,response:ReturnType<typeof page>,fn:string,args:(q:Q)=>unknown[])=>
  app.get<{Querystring:Q}>(path,{schema:{security,response,querystring:object({...shared,...filters},[])}},async(req,reply)=>{
   const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'staff_required');
   reply.header('Cache-Control','no-store');
   const q=req.query as Q;
   const values=[a.id,q.cursor??null,Number(q.limit??50),q.brokerId??null,q.broker??null,...args(q)];
   try{return (await pool.query(`SELECT public.${fn}(${values.map((_,i)=>'$'+(i+1)).join(',')}) result`,values)).rows[0].result;}
   catch(e){const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'forbidden');if(code==='22023')throw new ApiError(400,'invalid_request');throw e;}
  });
 list<Opportunities>('/api/v1/staff/opportunities',{status:{type:'string',enum:['in_review','returned','rejected','awaiting_terms','approved','live','withdrawn','cancelled','completed']},
  categoryId:uuid,originCountryId:uuid,destinationCountryId:uuid,q:text},opportunities,'owner_broker_opportunities',
  q=>[q.status??null,q.categoryId??null,q.originCountryId??null,q.destinationCountryId??null,q.q??null]);
 list<Deals>('/api/v1/staff/active-deals',{funding:{type:'string',enum:['full','partial']}},deals,'owner_broker_active_deals',q=>[q.funding??null]);
 list<Shipments>('/api/v1/staff/shipments',{stage:{type:'string',pattern:'^[0-6]$'},lateOnly:{type:'string',enum:['true','false']}},shipments,'owner_broker_shipments',
  q=>[q.stage===undefined?null:Number(q.stage),q.lateOnly==='true']);
}
