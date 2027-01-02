import type {FastifyInstance} from 'fastify';
import type {Pool,PoolClient} from 'pg';
import {actor,ApiError,type Verify} from './auth.js';
import {apiErrorResponse} from './admin-read-contracts.js';
import {tx} from './db.js';

// Opportunities, shipments, the escrow statement (migration 258) and the payout (257).
// The database decides who may see or do what; this layer validates and describes the wire.
const string={type:'string'},nullableString={type:'string',nullable:true},boolean={type:'boolean'};
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'},nullableUuid={...uuid,nullable:true};
const cents={type:'string',pattern:'^[0-9]{1,30}$'},signed={type:'string',pattern:'^-?[0-9]{1,30}$'},count={type:'integer',minimum:0};
const hash={type:'string',pattern:'^[0-9a-f]{64}$'};
const object=(properties:Record<string,unknown>,required=Object.keys(properties))=>({type:'object',properties,required,additionalProperties:false});
const nullable=(schema:Record<string,unknown>)=>({...schema,nullable:true});
const array=(items:Record<string,unknown>)=>({type:'array',items});
const ok=(schema:Record<string,unknown>)=>({200:schema,...Object.fromEntries([400,401,403,404,409,422,429,500,503].map(s=>[s,apiErrorResponse]))});
const page=(item:Record<string,unknown>)=>ok(object({items:array(object(item)),hasMore:boolean,nextCursor:nullableUuid}));
const listing={id:uuid,listingNumber:string,name:string,brokerId:uuid,brokerName:string};
const opportunities=page({...listing,categoryId:uuid,originCountryId:uuid,destinationCountryId:uuid,status:string,
 fundingTargetCents:cents,expectedSaleCents:cents,cycleDays:count,submittedAt:nullableString});
const activeDeals=page({...listing,status:{type:'string',enum:['approved','live']},targetCents:cents,fundedCents:cents,remainingCents:cents,fundedPercent:count,
 brokerCents:cents,investorCents:cents,treasuryCents:cents,liveAt:nullableString});
const shipments=page({id:uuid,shipmentNumber:count,shipmentName:string,listingId:uuid,listingNumber:string,listingName:string,status:{type:'string',enum:['live','completed']},
 brokerId:uuid,brokerName:string,originCountryId:uuid,destinationCountryId:uuid,stageNo:count,stageName:nullableString,currentStep:nullableString,plannedAt:nullableString,
 late:boolean,opened:boolean,awaitingVerification:count,expensesAwaiting:count,changesAwaiting:count});
const deal=ok(object({...listing,status:string,originCountryId:uuid,destinationCountryId:uuid,liveAt:nullableString,
 targetCents:cents,fundedCents:cents,remainingCents:cents,brokerCents:cents,investorCents:cents,treasuryCents:cents,brokerDueCents:cents,decisionReason:nullableString,
 shipments:array(object({id:uuid,name:string,opened:boolean,openedAt:nullableString,stageNo:count,stageName:nullableString})),
 escrow:nullable(object({code:string,openedAt:string,balanceCents:signed,inCents:cents,outCents:cents}))}));
const statement=page({id:uuid,journalId:uuid,kind:string,postedAt:string,amountCents:signed,balanceCents:signed,otherSide:nullableString,otherSides:count});
const payout=ok(object({listingId:uuid,listingStatus:string,revision:count,blockers:array(string),
 calculation:nullable(object({capitalCents:cents,salesReceivedCents:cents,expensesPaidCents:cents,grossCents:signed,feeCents:cents,netCents:signed,brokerShareCents:cents,investorPoolCents:signed,payoutCents:cents})),
 proposal:nullable(object({id:uuid,revision:count,candidateHash:hash,state:{type:'string',enum:['proposed','approved','paid','returned','stale']},
  proposedAt:string,proposedByYou:boolean,proposedByName:nullableString,decidedAt:nullableString,decidedByName:nullableString,decisionReason:nullableString,
  paidAt:nullableString,paidByName:nullableString,journalId:nullableUuid,
  payees:nullable(array(object({kind:string,partyId:nullableUuid,name:nullableString,capitalCents:nullable(cents),resultCents:nullable(signed),amountCents:cents})))})),
 approvalEnabled:boolean,paymentEnabled:boolean,canPropose:boolean,canDecide:boolean,canPay:boolean}));
const proposed=ok(object({id:uuid,revision:count,candidateHash:hash}));
const decided=ok(object({id:uuid,state:{type:'string',enum:['approved','returned']}}));
const paid=ok(object({id:uuid,state:{type:'string',enum:['paid']},journalId:nullableUuid,paidAt:string}));

const text={type:'string',minLength:2,maxLength:100},limit={type:'string',pattern:'^(?:[1-9]|[1-9][0-9]|100)$'};
const security=[{bearerAuth:[]}],params=object({id:uuid});
interface Shared{cursor?:string;limit?:string;broker?:string}
interface Opportunities extends Shared{status?:string;categoryId?:string;originCountryId?:string;destinationCountryId?:string;q?:string}
interface ActiveDeals extends Shared{funding?:string}
interface Shipments extends Shared{status?:string;stage?:string;lateOnly?:string}

function fail(e:unknown):never{
 const {code,message}=e as {code?:string;message?:string};
 if(code==='42501')throw new ApiError(403,message==='independent_approval_required'?message:'forbidden');
 if(code==='P0002')throw new ApiError(404,'not_found');
 if(code==='22023')throw new ApiError(400,'invalid_request');
 // The deal moved on, someone else is writing to it, or the same step already happened.
 if(['40001','40P01','55P03','23505'].includes(code??''))throw new ApiError(409,message==='payout_already_proposed'?message:'payout_changed');
 if(code==='23514')throw new ApiError(422,'payout_not_ready');
 if(code==='55000')throw new ApiError(503,'payout_disabled');
 throw e;
}

export function registerAdminDeals(app:FastifyInstance,pool:Pool,verify:Verify){
 const staff=async(req:Parameters<typeof actor>[0])=>{const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'staff_required');return a.id};
 const call=async(c:Pool|PoolClient,fn:string,values:unknown[])=>(await c.query(`SELECT public.${fn}(${values.map((_,i)=>'$'+(i+1)).join(',')}) result`,values)).rows[0].result;
 const list=<Q extends Shared>(path:string,filters:Record<string,unknown>,response:ReturnType<typeof page>,fn:string,args:(q:Q)=>unknown[])=>
  app.get<{Querystring:Q}>(path,{schema:{security,response,querystring:object({cursor:uuid,limit,broker:text,...filters},[])}},async(req,reply)=>{
   const id=await staff(req);reply.header('Cache-Control','no-store');
   const q=req.query as Q;
   try{return await call(pool,fn,[id,q.cursor??null,Number(q.limit??50),q.broker??null,...args(q)])}catch(e){fail(e)}
  });
 list<Opportunities>('/api/v1/staff/opportunities',{status:{type:'string',enum:['in_review','returned','rejected','awaiting_terms','approved','live','withdrawn','cancelled','completed']},
  categoryId:uuid,originCountryId:uuid,destinationCountryId:uuid,q:text},opportunities,'staff_opportunities',
  q=>[q.status??null,q.categoryId??null,q.originCountryId??null,q.destinationCountryId??null,q.q??null]);
 list<ActiveDeals>('/api/v1/staff/active-deals',{funding:{type:'string',enum:['full','partial']}},activeDeals,'staff_active_deals',q=>[q.funding??null]);
 list<Shipments>('/api/v1/staff/shipments',{status:{type:'string',enum:['live','completed']},stage:{type:'string',pattern:'^[0-6]$'},lateOnly:{type:'string',enum:['true','false']}},shipments,'staff_shipments',
  q=>[q.status??null,q.stage===undefined?null:Number(q.stage),q.lateOnly==='true']);

 app.get<{Params:{id:string}}>('/api/v1/staff/deals/:id',{schema:{security,params,response:deal}},async(req,reply)=>{
  const id=await staff(req);reply.header('Cache-Control','no-store');
  try{return await call(pool,'staff_deal',[id,req.params.id])}catch(e){fail(e)}
 });
 app.get<{Params:{id:string};Querystring:{cursor?:string;limit?:string}}>('/api/v1/staff/deals/:id/escrow',{schema:{security,params,response:statement,querystring:object({cursor:uuid,limit},[])}},async(req,reply)=>{
  const id=await staff(req);reply.header('Cache-Control','no-store');
  try{return await call(pool,'staff_escrow_statement',[id,req.params.id,req.query.cursor??null,Number(req.query.limit??50)])}catch(e){fail(e)}
 });
 app.get<{Params:{id:string}}>('/api/v1/staff/deals/:id/payout',{schema:{security,params,response:payout}},async(req,reply)=>{
  const id=await staff(req);reply.header('Cache-Control','no-store');
  try{return await tx(pool,c=>call(c,'payout_read',[id,req.params.id]),{snapshot:true})}catch(e){fail(e)}
 });
 app.post<{Params:{id:string};Body:{revision:number}}>('/api/v1/staff/deals/:id/payout',{schema:{security,params,response:proposed,body:object({revision:count})}},async(req,reply)=>{
  const id=await staff(req);reply.header('Cache-Control','no-store');
  try{return await tx(pool,c=>call(c,'payout_propose',[id,req.params.id,req.body.revision]),{snapshot:true})}catch(e){fail(e)}
 });
 app.post<{Params:{id:string};Body:{proposalId:string;candidateHash:string;action:string;reason:string}}>('/api/v1/staff/deals/:id/payout/decision',{schema:{security,params,response:decided,
  body:object({proposalId:uuid,candidateHash:hash,action:{type:'string',enum:['approve','return']},reason:{type:'string',minLength:1,maxLength:1000}})}},async(req,reply)=>{
  const id=await staff(req);reply.header('Cache-Control','no-store');
  const b=req.body;
  try{return await tx(pool,c=>call(c,'payout_decide',[id,req.params.id,b.proposalId,b.candidateHash,b.action,b.reason]),{snapshot:true})}catch(e){fail(e)}
 });
 app.post<{Params:{id:string};Body:{proposalId:string}}>('/api/v1/staff/deals/:id/payout/payment',{schema:{security,params,response:paid,body:object({proposalId:uuid})}},async(req,reply)=>{
  const id=await staff(req);reply.header('Cache-Control','no-store');
  try{return await tx(pool,c=>call(c,'payout_pay',[id,req.params.id,req.body.proposalId]))}catch(e){fail(e)}
 });
}
