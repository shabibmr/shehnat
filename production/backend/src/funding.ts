import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,customer,permission,staff,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const security=[{bearerAuth:[]}],params={type:'object',required:['id'],properties:{id:uuid}};
export function registerFunding(app:FastifyInstance,pool:Pool,verify:Verify){
 for(const [route,source,perm] of [['/api/v1/me/listings/:id/deposit','manager','listing.create'],['/api/v1/listings/:id/contributions','investor','investment.create']] as const){
 app.post<{Params:{id:string};Body:{amountCents:string;review?:{listingVersionId:string;ruleCode:string;ruleRevision:number;riskAcknowledged:true}}}>(route,{schema:{security,params,body:{type:'object',additionalProperties:false,required:['amountCents'],properties:{amountCents:{type:'string',pattern:'^[1-9][0-9]{0,9}$'},...(source==='investor'?{review:{type:'object',additionalProperties:false,required:['listingVersionId','ruleCode','ruleRevision','riskAcknowledged'],properties:{listingVersionId:uuid,ruleCode:{type:'string',minLength:1,maxLength:100},ruleRevision:{type:'integer',minimum:1},riskAcknowledged:{type:'boolean',const:true}}}}:{})}}}},async req=>{
 const a=await actor(req,pool,verify);customer(a);permission(a,perm);
 const key=req.headers['idempotency-key'];if(typeof key!=='string'||!/^[A-Za-z0-9_.:-]{1,100}$/.test(key))throw new ApiError(400,'idempotency_key_required');
 return tx(pool,async c=>{if(!(await c.query('SELECT internal_funding_enabled() enabled')).rows[0].enabled)throw new ApiError(503,'financial_execution_disabled');
 try{return (await c.query(source==='manager'?'SELECT public.fund_manager_deposit($1,$2,$3,$4) result':'SELECT public.fund_investor_reviewed($1,$2,$3,$4,$5) result',[req.params.id,a.id,req.body.amountCents,key,...(source==='investor'?[req.body.review??null]:[])])).rows[0].result}catch(e){const err=e as {code?:string;message?:string};if(err.message==='investment_review_changed')throw new ApiError(409,'investment_review_changed');if(err.code==='22023')throw new ApiError(400,err.message==='investment_review_required'?'investment_review_required':'invalid_request');if(err.code==='42501')throw new ApiError(403,'forbidden');if(err.code==='P0002')throw new ApiError(404,'not_found');if(err.code==='55000')throw new ApiError(503,'financial_execution_disabled');if(['40001','55P03','40P01'].includes(err.code??''))throw new ApiError(409,'concurrent_funding_update');if(err.code==='P0001')throw new ApiError(409,err.message==='insufficient funds'?'insufficient_funds':err.message==='funding idempotency conflict'?'idempotency_conflict':'funding_rejected');throw e}});
 });
 }
 app.get<{Params:{id:string}}>('/api/v1/listings/:id/funding',{schema:{security,params}},async(req,reply)=>{
 const a=await actor(req,pool,verify);const p=customer(a);reply.header('Cache-Control','no-store');
 const r=await pool.query(`SELECT l.id,l.status,v.funding_target_cents::text target_cents,(s.raised_cents-s.refunded_cents)::text raised_cents,greatest(v.funding_target_cents-s.raised_cents+s.refunded_cents,0)::text remaining_cents,CASE WHEN coalesce(sd.deposit_waived,false) THEN '0' ELSE ceil(v.funding_target_cents::numeric*v.manager_capital_pct/100)::text END manager_deposit_cents,coalesce(sd.deposit_waived,false) deposit_waived,sd.stand_in_cents FROM listings l JOIN listing_versions v ON v.id=l.approved_version_id JOIN listing_capital_summary s ON s.listing_id=l.id LEFT JOIN public.approved_shareholder_disclosure sd ON sd.listing_version_id=v.id WHERE l.id=$1 AND (l.manager_party_id=$2 OR (l.status='live' AND EXISTS(SELECT 1 FROM parties p JOIN party_roles r ON r.party_id=p.id AND r.role_code='investor' AND r.status='active' WHERE p.id=$2 AND p.kyc_status='approved' AND p.status='active' AND NOT EXISTS(SELECT 1 FROM party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('investment_block','account_suspension') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL))) OR EXISTS(SELECT 1 FROM contributions c WHERE c.listing_id=l.id AND c.party_id=$2))`,[req.params.id,p]);
 if(!r.rowCount)throw new ApiError(404,'not_found');return r.rows[0];
 });
 app.get<{Params:{id:string}}>('/api/v1/staff/listings/:id/funding-reconciliation',{schema:{security,params}},async(req,reply)=>{
 const a=await actor(req,pool,verify);staff(a,'listing.review');reply.header('Cache-Control','no-store');
 try{return (await pool.query('SELECT public.staff_funding_reconciliation($1,$2) result',[a.id,req.params.id])).rows[0].result}catch(e){const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'forbidden');if(code==='P0002')throw new ApiError(404,'not_found');throw e}
 });
 app.post<{Params:{id:string};Body:{requestId?:string;version:number;action:string;reason:string}}>('/api/v1/staff/listings/:id/cancellation',{schema:{security,params,body:{type:'object',additionalProperties:false,required:['version','action','reason'],properties:{requestId:uuid,version:{type:'integer',minimum:1},action:{type:'string',enum:['propose','approve','reject','execute']},reason:{type:'string',minLength:1,maxLength:1000}}}}},async(req,reply)=>{
 const a=await actor(req,pool,verify);staff(a,'treasury.manage');const b=req.body;if((b.action==='propose')===Boolean(b.requestId))throw new ApiError(400,'invalid_request');
 const result=await tx(pool,async c=>{try{return (await c.query('SELECT public.cancellation_command($1,$2,$3,$4,$5,$6) result',[a.id,req.params.id,b.requestId??null,b.version,b.action,b.reason])).rows[0].result}catch(e){const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'forbidden');if(code==='P0002')throw new ApiError(404,'not_found');if(code==='55000')throw new ApiError(503,'financial_execution_disabled');if(['P0001','40001','23505','40P01','55P03'].includes(code??''))throw new ApiError(409,'cancellation_rejected');if(code==='22023')throw new ApiError(400,'invalid_request');throw e}});
 return reply.code(b.action==='propose'?201:200).send(result);
 });
}
}
