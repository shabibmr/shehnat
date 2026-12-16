import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
import {apiErrorResponse} from './admin-read-contracts.js';
import {shipmentResponses} from './shipment-response-contracts.js';
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'},security=[{bearerAuth:[]}],params={type:'object',required:['id'],properties:{id:uuid}};
const reason={type:'string',minLength:1,maxLength:1000},version={type:'integer',minimum:1},revision={type:'integer',minimum:0};
const body=(properties:Record<string,unknown>,required:string[])=>({type:'object',additionalProperties:false,properties,required});
// Exact SQL command receipts in migration 065. Replay omits decision-only fields.
const responseErrors=Object.fromEntries([400,401,403,404,409,422,429,500,503].map(status=>[status,apiErrorResponse]));
const receiptFields={id:uuid,status:{type:'string'},version,replayed:{type:'boolean'}};
const receipt=(extra:Record<string,unknown>={},required=Object.keys(receiptFields))=>body({...receiptFields,...extra},required);
const nullableRevision={type:'integer',nullable:true};
const resalePreflightFields={incidentId:uuid,version,amountCents:{type:'string',pattern:'^[1-9][0-9]{0,11}$'},countryScreenPassed:{type:'boolean',enum:[true]},saleEvidenceChecked:{type:'boolean',enum:[true]},knownShareholderBuyer:{type:'boolean'},ownerReviewRequired:{type:'boolean'},marketPriceReviewRequired:{type:'boolean'},buyerIdentityVerificationRequired:{type:'boolean',enum:[true]},financialExecutionAuthorized:{type:'boolean',enum:[false]}};
const commandResponses={
 resalePreflight:{200:body(resalePreflightFields,Object.keys(resalePreflightFields)),...responseErrors},
 amendmentDecision:{200:receipt({planRevision:nullableRevision,effectiveCycleDays:nullableRevision}),...responseErrors},
 incidentDecision:{200:receipt({financialExecutionAuthorized:{type:'boolean',enum:[false]}}),...responseErrors},
 zeroWriteoff:{200:receipt({resolutionId:uuid,receivedCents:{type:'string',enum:['0']}},[...Object.keys(receiptFields),'resolutionId','receivedCents']),...responseErrors},
};
function fail(e:unknown):never{if(e instanceof ApiError)throw e;const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'forbidden');if(code==='P0002')throw new ApiError(404,'not_found');if(code==='55000')throw new ApiError(503,'shipment_amendments_disabled');if(['22023','22P02'].includes(code??''))throw new ApiError(400,'invalid_request');if(code==='23514')throw new ApiError(422,'amendment_validation_failed');if(['P0001','40001','23505','40P01','55P03'].includes(code??''))throw new ApiError(409,'amendment_conflict');throw e}
// Validate the nonposting producer receipt before Fastify serializes it.
// Response schemas alone are not a runtime authorization boundary.
export function validateResalePreflightReceipt(value:unknown,incidentId:string,expectedVersion:number,amountCents:string){
 const r=value as Record<string,unknown>|null;
 if(!r||typeof r!=='object'||Array.isArray(r)||
 typeof r.incidentId!=='string'||r.incidentId.toLowerCase()!==incidentId.toLowerCase()||
 r.version!==expectedVersion||r.amountCents!==amountCents||
 r.countryScreenPassed!==true||r.saleEvidenceChecked!==true||
 typeof r.knownShareholderBuyer!=='boolean'||
 r.ownerReviewRequired!==r.knownShareholderBuyer||r.marketPriceReviewRequired!==r.knownShareholderBuyer||
 r.buyerIdentityVerificationRequired!==true||r.financialExecutionAuthorized!==false)
 throw new ApiError(500,'internal_error');
 return r;
}
export function registerAmendments(app:FastifyInstance,pool:Pool,verify:Verify){
 async function command(sql:string,args:unknown[]){try{return await tx(pool,async c=>(await c.query(sql,args)).rows[0].result)}catch(e){fail(e)}}
 app.get<{Params:{id:string};Querystring:{offset?:string}}>('/api/v1/shipments/:id/amendments',{schema:{security,params,response:shipmentResponses.amendmentRead,querystring:body({offset:{type:'string',pattern:'^(?:0|[1-9][0-9]{0,4}|100000)$'}},[])}},async(req,reply)=>{const a=await actor(req,pool,verify);reply.header('Cache-Control','no-store');return command('SELECT public.amendment_read($1,$2,$3) result',[a.id,req.params.id,Number(req.query.offset??0)])});
 app.post<{Params:{id:string};Body:{stepId:string;planRevision:number;executionVersion:number;kind:string;value:number|string|null|Record<string,unknown>;reason:string;documentVersionId:string}}>('/api/v1/shipments/:id/amendments',{schema:{security,params,response:shipmentResponses.amendmentProposal,body:body({stepId:uuid,planRevision:revision,executionVersion:revision,kind:{type:'string',enum:['duration','owner','reorder','stage','skip','assigned_user','cost','add','remove']},value:{...body({id:uuid,name:{type:'string',minLength:1,maxLength:200},ownerKind:{type:'string',enum:['manager','operations']},durationDays:{type:'integer',minimum:0,maximum:365},stage:{type:'integer',minimum:1,maximum:5},costCents:{type:'string',pattern:'^(0|[1-9][0-9]{0,9})$'},verificationRequired:{type:'boolean'},requiredDocuments:{type:'array',maxItems:20,uniqueItems:true,items:{type:'string',minLength:1,maxLength:100}}},['id','name','ownerKind','durationDays','stage','costCents','verificationRequired','requiredDocuments']),type:['integer','string','null','object'],minimum:0,maximum:999,maxLength:100},reason,documentVersionId:uuid},['stepId','planRevision','executionVersion','kind','value','reason','documentVersionId'])}},async(req,reply)=>{const a=await actor(req,pool,verify),b=req.body,k=req.headers['idempotency-key'];if(typeof k!=='string'||!/^[A-Za-z0-9_.:-]{1,100}$/.test(k))throw new ApiError(400,'idempotency_key_required');const result=await command('SELECT public.amendment_propose($1,$2,$3,$4,$5,$6,$7::jsonb,$8,$9,$10) result',[a.id,req.params.id,b.stepId,b.planRevision,b.executionVersion,b.kind,JSON.stringify(b.value),b.reason,b.documentVersionId,k]);return reply.code(result.replayed?200:201).send(result)});
 app.post<{Params:{id:string};Body:{version:number;action:string;reason:string}}>('/api/v1/staff/shipment-amendments/:id/decision',{schema:{security,params,response:commandResponses.amendmentDecision,body:body({version,action:{type:'string',enum:['approve','finance_approve','reject','cancel']},reason},['version','action','reason'])}},async req=>{const a=await actor(req,pool,verify),b=req.body;return command('SELECT public.amendment_decide($1,$2,$3,$4,$5) result',[a.id,req.params.id,b.version,b.action,b.reason])});
 app.post<{Params:{id:string};Body:{kind:string;proposedOutcome?:string;reason:string;documentVersionId:string}}>('/api/v1/shipments/:id/incidents',{schema:{security,params,response:shipmentResponses.incidentProposal,body:body({kind:{type:'string',enum:['delay','lost','seized','rejected','unpaid']},proposedOutcome:{type:'string',enum:['write_off','resale']},reason,documentVersionId:uuid},['kind','reason','documentVersionId'])}},async(req,reply)=>{const a=await actor(req,pool,verify),b=req.body,k=req.headers['idempotency-key'];if(typeof k!=='string'||!/^[A-Za-z0-9_.:-]{1,100}$/.test(k))throw new ApiError(400,'idempotency_key_required');const result=await command('SELECT public.incident_report($1,$2,$3,$4,$5,$6,$7) result',[a.id,req.params.id,b.kind,b.proposedOutcome??null,b.reason,b.documentVersionId,k]);return reply.code(result.replayed?200:201).send(result)});
 app.post<{Params:{id:string};Body:{version:number;action:string;reason:string}}>('/api/v1/staff/shipment-incidents/:id/decision',{schema:{security,params,response:commandResponses.incidentDecision,body:body({version,action:{type:'string',enum:['review','reject','resolve']},reason},['version','action','reason'])}},async req=>{const a=await actor(req,pool,verify),b=req.body;return command('SELECT public.incident_decide($1,$2,$3,$4,$5) result',[a.id,req.params.id,b.version,b.action,b.reason])});
 app.post<{Params:{id:string};Body:{version:number;reason:string}}>('/api/v1/staff/shipment-incidents/:id/execute-zero-writeoff',{schema:{security,params,response:commandResponses.zeroWriteoff,body:body({version,reason},['version','reason'])}},async req=>{const a=await actor(req,pool,verify),b=req.body;return command('SELECT public.incident_execute_zero_writeoff($1,$2,$3,$4) result',[a.id,req.params.id,b.version,b.reason])});
 app.post<{Params:{id:string};Body:{version:number;buyerPartyId?:string;buyerName?:string;buyerCountryId:string;amountCents:string;documentVersionId:string}}>('/api/v1/staff/shipment-incidents/:id/resale-preflight',{schema:{security,params,response:commandResponses.resalePreflight,body:body({version,buyerPartyId:uuid,buyerName:{type:'string',minLength:1,maxLength:200},buyerCountryId:uuid,amountCents:{type:'string',pattern:'^[1-9][0-9]{0,11}$'},documentVersionId:uuid},['version','buyerCountryId','amountCents','documentVersionId'])}},async(req,reply)=>{const a=await actor(req,pool,verify),b=req.body;reply.header('Cache-Control','no-store');return validateResalePreflightReceipt(await command('SELECT public.incident_resale_preflight($1,$2,$3,$4,$5,$6,$7,$8) result',[a.id,req.params.id,b.version,b.buyerPartyId??null,b.buyerName??null,b.buyerCountryId,b.amountCents,b.documentVersionId]),req.params.id,b.version,b.amountCents)});

}
