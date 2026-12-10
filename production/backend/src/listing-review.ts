import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,customer,permission,staff,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const params={type:'object',required:['id'],properties:{id:uuid}},security=[{bearerAuth:[]}],version={type:'integer',minimum:1};
const schema=(properties:Record<string,unknown>,required:string[])=>({type:'object',additionalProperties:false,properties,required});
export function registerListingReview(app:FastifyInstance,pool:Pool,verify:Verify){
 app.post<{Params:{id:string};Body:{version:number;reason:string}}>('/api/v1/me/listings/:id/withdraw',{schema:{security,params,body:schema({version,reason:{type:'string',minLength:1,maxLength:1000}},['version','reason'])}},async req=>{
 const a=await actor(req,pool,verify);customer(a);permission(a,'listing.create');
 return tx(pool,async c=>{try{return (await c.query('SELECT public.trade_withdraw_listing($1,$2,$3,$4) result',[a.id,req.params.id,req.body.version,req.body.reason])).rows[0].result}catch(e){const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'forbidden');if(code==='P0002')throw new ApiError(404,'not_found');if(['40001','55P03','40P01'].includes(code??''))throw new ApiError(409,'withdrawal_unavailable');if(code==='22023')throw new ApiError(400,'invalid_request');throw e}});
 });
 app.get<{Params:{id:string};Querystring:{offset?:string}}>('/api/v1/me/listings/:id/lifecycle',{schema:{security,params,querystring:schema({offset:{type:'string',pattern:'^[0-9]{1,6}$'}},[])}},async(req,reply)=>{
 const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
 try{return (await pool.query('SELECT public.trade_own_lifecycle($1,$2,$3) result',[a.id,req.params.id,Number(req.query.offset??0)])).rows[0].result}catch(e){const code=(e as {code?:string}).code;if(code==='P0002')throw new ApiError(404,'not_found');if(code==='22023')throw new ApiError(400,'invalid_request');throw e}
 });

 app.post<{Params:{id:string};Body:{version:number}}>('/api/v1/me/listings/:id/review-request',{schema:{security,params,body:schema({version},['version'])}},async req=>{
 const a=await actor(req,pool,verify);permission(a,'listing.create');customer(a);
 return tx(pool,async c=>{try{return (await c.query('SELECT public.trade_recover_listing_review($1,$2,$3) result',[a.id,req.params.id,req.body.version])).rows[0].result}catch(e){const err=e as {code?:string;message?:string};if(err.code==='42501')throw new ApiError(403,'manager_required');if(err.code==='P0002')throw new ApiError(404,'not_found');if(err.code==='40001')throw new ApiError(409,'stale_listing');if(err.code==='22023')throw new ApiError(400,'invalid_request');if(err.code==='P0001'&&err.message==='listing_workflow_unavailable')throw new ApiError(503,'listing_workflow_unavailable');throw e}});
 });
 app.post<{Params:{id:string};Body:{version:number}}>('/api/v1/me/listings/:id/reopen',{schema:{security,params,body:schema({version},['version'])}},async req=>{
 const a=await actor(req,pool,verify);permission(a,'listing.create');customer(a);
 return tx(pool,async c=>{try{return (await c.query('SELECT public.trade_reopen_listing($1,$2,$3) result',[a.id,req.params.id,req.body.version])).rows[0].result}catch(e){const err=e as {code?:string};if(err.code==='42501')throw new ApiError(403,'manager_required');if(err.code==='40001')throw new ApiError(409,'reopen_not_returned');if(err.code==='22023')throw new ApiError(400,'invalid_request');throw e}});
 });
 app.get<{Params:{id:string}}>('/api/v1/staff/listing-reviews/:id',{schema:{security,params}},async req=>{const a=await actor(req,pool,verify);staff(a,'listing.review');return tx(pool,async c=>{try{return (await c.query('SELECT public.trade_read_review($1,$2) result',[a.id,req.params.id])).rows[0].result}catch(e){const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'assigned_reviewer_required');if(code==='P0002')throw new ApiError(404,'not_found');if(code==='40001')throw new ApiError(409,'stale_review');throw e}})});
 app.post<{Params:{id:string};Body:{version:number;marketPriceCents:string;assessment:string;outcome:string}}>('/api/v1/staff/listing-reviews/:id/assessment',{schema:{security,params,body:schema({version,marketPriceCents:{type:'string',pattern:'^[1-9][0-9]{0,17}$'},assessment:{type:'string',minLength:1,maxLength:2000},outcome:{type:'string',enum:['acceptable','unacceptable','review']}},['version','marketPriceCents','assessment','outcome'])}},async req=>{
 const a=await actor(req,pool,verify);staff(a,'listing.approve');const b=req.body;
 return tx(pool,async c=>{try{return (await c.query('SELECT public.trade_record_market_assessment($1,$2,$3,$4,$5,$6) result',[a.id,req.params.id,b.version,b.marketPriceCents,b.assessment,b.outcome])).rows[0].result}
 catch(e){const err=e as {code?:string;message?:string};if(err.code==='42501')throw new ApiError(403,'assigned_reviewer_required');if(err.code==='P0002')throw new ApiError(404,'not_found');if(err.code==='40001')throw new ApiError(409,err.message==='stale_review'?'stale_review':'stale_version');if(err.code==='22023')throw new ApiError(400,'invalid_assessment');throw e}});

 });
 app.post<{Params:{id:string};Body:{version:number;managerCapitalPct:number;investorProfitPct:number;minimumInvestmentCents:string;reason:string}}>('/api/v1/staff/listing-reviews/:id/terms-offer',{schema:{security,params,body:schema({version,managerCapitalPct:{type:'integer',minimum:20,maximum:90},investorProfitPct:{type:'integer',minimum:40,maximum:95},minimumInvestmentCents:{type:'string',pattern:'^[1-9][0-9]{0,9}$'},reason:{type:'string',minLength:1,maxLength:1000}},['version','managerCapitalPct','investorProfitPct','minimumInvestmentCents','reason'])}},async req=>{
 const a=await actor(req,pool,verify);staff(a,'listing.approve');const b=req.body;if(!b.reason.trim())throw new ApiError(400,'reason_required');
 return tx(pool,async c=>{try{return (await c.query('SELECT public.trade_offer_listing_terms($1,$2,$3,$4,$5,$6,$7) result',[a.id,req.params.id,b.version,b.managerCapitalPct,b.investorProfitPct,b.minimumInvestmentCents,b.reason])).rows[0].result}
 catch(e){const err=e as {code?:string;message?:string};if(err.code==='42501')throw new ApiError(403,'assigned_reviewer_required');if(err.code==='P0002')throw new ApiError(404,'not_found');if(err.code==='40001')throw new ApiError(409,err.message==='stale_review'?'stale_review':'stale_version');if(err.code==='22023')throw new ApiError(400,'invalid_terms_offer');if(['P0001','23505','23514'].includes(err.code??''))throw new ApiError(422,'terms_offer_rejected');throw e}});

 });
 app.get<{Params:{id:string}}>('/api/v1/me/listings/:id/terms-offers',{schema:{security,params}},async req=>{const a=await actor(req,pool,verify);const p=customer(a);return {items:(await pool.query("SELECT o.*,v.revision,r.decision,r.accepted_version_id,l.version listing_version,l.status listing_status FROM listing_terms_offers o JOIN listing_versions v ON v.id=o.listing_version_id JOIN listings l ON l.id=v.listing_id LEFT JOIN listing_terms_responses r ON r.offer_id=o.id WHERE l.id=$1 AND l.manager_party_id=$2 ORDER BY o.created_at DESC",[req.params.id,p])).rows}});
 app.post<{Params:{id:string};Body:{version:number;offerId:string;decision:string}}>('/api/v1/me/listings/:id/terms-response',{schema:{security,params,body:schema({version,offerId:uuid,decision:{type:'string',enum:['accept','decline']}},['version','offerId','decision'])}},async req=>{
 const a=await actor(req,pool,verify);permission(a,'listing.create');customer(a);const b=req.body;
 return tx(pool,async c=>{try{return (await c.query('SELECT public.trade_respond_listing_terms($1,$2,$3,$4,$5) result',[a.id,req.params.id,b.version,b.offerId,b.decision])).rows[0].result}
 catch(e){const err=e as {code?:string;message?:string};if(err.code==='42501')throw new ApiError(403,'manager_required');if(err.code==='P0002')throw new ApiError(404,'not_found');if(err.code==='40001'||err.code==='55P03')throw new ApiError(409,'stale_terms_offer');if(err.code==='22023')throw new ApiError(400,'invalid_terms_response');if(err.code==='P0001'&&err.message==='listing_workflow_unavailable')throw new ApiError(503,'listing_workflow_unavailable');if(['P0001','23505','23514'].includes(err.code??''))throw new ApiError(422,err.message==='waiver_not_supported'?'waiver_not_supported':'terms_response_rejected');throw e}});
 });
 app.post<{Params:{id:string};Body:{version:number;action:string;reason?:string}}>('/api/v1/staff/listing-reviews/:id/decision',{schema:{security,params,body:schema({version,action:{type:'string',enum:['approve','reject','return']},reason:{type:'string',minLength:1,maxLength:1000}},['version','action'])}},async req=>{
 const a=await actor(req,pool,verify);staff(a,'listing.approve');if(req.body.action!=='approve'&&!req.body.reason?.trim())throw new ApiError(400,'reason_required');
 return tx(pool,async c=>{
 try{return (await c.query('SELECT public.listing_decide_review($1,$2,$3,$4,$5) result',[a.id,req.params.id,req.body.version,req.body.action,req.body.reason??null])).rows[0].result}
 catch(e){const code=(e as {code?:string}).code;if(code==='55P03'||code==='40001')throw new ApiError(409,'concurrent_listing_update');if(code==='42501')throw new ApiError(403,'assigned_reviewer_required');if(code==='P0002')throw new ApiError(404,'not_found');if(code==='22023')throw new ApiError(400,'invalid_decision');if(code==='P0001'||code==='23514')throw new ApiError(422,'listing_decision_rejected');throw e}

 });
 });
}
