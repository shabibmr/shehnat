import {adminMasterResponses,apiErrorResponse} from './admin-read-contracts.js';
import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,staff,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
const security=[{bearerAuth:[]}];
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const str=(max:number)=>({type:'string',minLength:1,maxLength:max});
const ver={type:'integer',minimum:1,maximum:2147483647};
const body=(properties:Record<string,unknown>,required:string[])=>({type:'object',additionalProperties:false,properties,required});
const kinds=['product-categories','expense-categories','country-restrictions','prohibited-goods'];
const categories=kinds.slice(0,2);
const kindParams=(values:string[])=>body({kind:{type:'string',enum:values}},['kind']);
const idParams=body({id:uuid},['id']);
type Category={id?:string;version?:number;code:string;name:string;parentId?:string;active:boolean;sortOrder:number;reason:string};
type Goods={id?:string;version?:number;name:string;active:boolean;reason:string};
function fail(e:unknown):never{const err=e as {code?:string;message?:string};switch(err.code){case '42501':throw new ApiError(403,'forbidden');case 'P0002':throw new ApiError(404,'not_found');case '40001':case '23505':throw new ApiError(409,err.code==='23505'?'duplicate_master':'stale_version');case '22023':throw new ApiError(400,'invalid_request');case '23514':throw new ApiError(422,['category_cycle','active_children','invalid_parent'].includes(err.message??'')?err.message!:'invalid_master');default:throw e}}
export function registerMasterData(app:FastifyInstance,pool:Pool,verify:Verify){
 const nullableString={type:'string',nullable:true};
 const catalogueRow={type:'object',additionalProperties:false,required:['id','code','revision','name','status','context','effective_from','effective_to'],properties:{id:uuid,code:{type:'string'},revision:ver,name:{type:'string'},status:{type:'string',enum:['draft','approved','published','retired']},context:nullableString,effective_from:nullableString,effective_to:nullableString}};
 const catalogueResponse={200:{type:'object',additionalProperties:false,required:['items','hasMore'],properties:{items:{type:'array',items:catalogueRow},hasMore:{type:'boolean'}}},...Object.fromEntries([400,401,403,404,409,422,429,500,503].map(status=>[status,apiErrorResponse]))};
 app.get<{Params:{kind:string};Querystring:{offset?:string}}>('/api/v1/staff/configuration/:kind',{schema:{security,response:catalogueResponse,params:kindParams(['financial-rules','approval-workflows','step-templates']),querystring:body({offset:{type:'string',pattern:'^(?:0|[1-9][0-9]{0,4}|100000)
 app.get<{Params:{kind:string};Querystring:{offset?:string}}>('/api/v1/staff/master-data/:kind',{schema:{security,response:adminMasterResponses.masterList,params:kindParams(kinds),querystring:body({offset:{type:'string',pattern:'^[0-9]{1,6}$'}},[])}},async(req,reply)=>{
 const a=await actor(req,pool,verify);staff(a,'settings.manage');reply.header('Cache-Control','no-store');
 try{return (await pool.query('SELECT public.master_read($1,$2,$3) result',[a.id,req.params.kind,Number(req.query.offset??0)])).rows[0].result}catch(e){fail(e)}
 });
 app.post<{Params:{kind:string};Body:Category}>('/api/v1/staff/master-data/:kind/categories',{schema:{security,response:adminMasterResponses.categorySave,params:kindParams(categories),body:body({id:uuid,version:ver,code:{type:'string',pattern:'^[a-z][a-z0-9_-]{0,29}$'},name:str(100),parentId:uuid,active:{type:'boolean'},sortOrder:{type:'integer',minimum:0,maximum:100000},reason:str(1000)},['code','name','active','sortOrder','reason'])}},async req=>{
 const a=await actor(req,pool,verify);staff(a,'settings.manage');const b=req.body;
 return tx(pool,async c=>{try{return (await c.query('SELECT public.master_category_save($1,$2,$3,$4,$5,$6,$7,$8,$9,$10) result',[a.id,req.params.kind,b.id??null,b.version??null,b.code,b.name,b.parentId??null,b.active,b.sortOrder,b.reason])).rows[0].result}catch(e){fail(e)}});
 });
 app.post<{Body:{countryId:string;restrictionType:string;reason:string}}>('/api/v1/staff/master-data/country-restrictions',{schema:{security,response:adminMasterResponses.countryBlock,body:body({countryId:uuid,restrictionType:{type:'string',enum:['registration','investment','shipment_origin','shipment_destination','banking','all']},reason:str(1000)},['countryId','restrictionType','reason'])}},async req=>{
 const a=await actor(req,pool,verify);staff(a,'settings.manage');const b=req.body;
 return tx(pool,async c=>{try{return (await c.query('SELECT public.master_country_block($1,$2,$3,$4) result',[a.id,b.countryId,b.restrictionType,b.reason])).rows[0].result}catch(e){fail(e)}});
 });
 app.post<{Params:{id:string};Body:{version:number;reason:string}}>('/api/v1/staff/master-data/country-restrictions/:id/revoke',{schema:{security,response:adminMasterResponses.countryBlock,params:idParams,body:body({version:ver,reason:str(1000)},['version','reason'])}},async req=>{
 const a=await actor(req,pool,verify);staff(a,'settings.manage');const b=req.body;
 return tx(pool,async c=>{try{return (await c.query('SELECT public.master_country_revoke($1,$2,$3,$4) result',[a.id,req.params.id,b.version,b.reason])).rows[0].result}catch(e){fail(e)}});
 });
 app.post<{Body:Goods}>('/api/v1/staff/master-data/prohibited-goods',{schema:{security,response:adminMasterResponses.goodsSave,body:body({id:uuid,version:ver,name:str(200),active:{type:'boolean'},reason:str(1000)},['name','active','reason'])}},async req=>{
 const a=await actor(req,pool,verify);staff(a,'settings.manage');const b=req.body;
 return tx(pool,async c=>{try{return (await c.query('SELECT public.master_goods_save($1,$2,$3,$4,$5,$6) result',[a.id,b.id??null,b.version??null,b.name,b.active,b.reason])).rows[0].result}catch(e){fail(e)}});
 });
 app.get<{Querystring:{offset?:string}}>('/api/v1/staff/shareholders',{schema:{security,response:adminMasterResponses.shareholders,querystring:body({offset:{type:'string',pattern:'^(?:0|[1-9][0-9]{0,4}|100000)$'}},[])}},async(req,reply)=>{const a=await actor(req,pool,verify);staff(a,'settings.manage');reply.header('Cache-Control','no-store');try{return (await pool.query('SELECT public.owner_shareholder_read($1,$2) result',[a.id,Number(req.query.offset??0)])).rows[0].result}catch(e){fail(e)}});
 app.post<{Params:{id:string};Body:{version:number;status:string;reason:string}}>('/api/v1/staff/shareholders/:id',{schema:{security,response:adminMasterResponses.shareholderSave,params:idParams,body:body({version:{type:'integer',minimum:0,maximum:2147483647},status:{type:'string',enum:['active','suspended']},reason:str(1000)},['version','status','reason'])}},async req=>{const a=await actor(req,pool,verify);staff(a,'settings.manage');return tx(pool,async c=>{try{return (await c.query('SELECT public.owner_shareholder_save($1,$2,$3,$4,$5) result',[a.id,req.params.id,req.body.version,req.body.status,req.body.reason])).rows[0].result}catch(e){fail(e)}})});
 app.get<{Params:{id:string};Querystring:{buyerPartyId:string}}>('/api/v1/staff/listings/:id/waiver-assessment',{schema:{security,response:adminMasterResponses.waiverAssessment,params:idParams,querystring:body({buyerPartyId:uuid},['buyerPartyId'])}},async(req,reply)=>{const a=await actor(req,pool,verify);staff(a,'treasury.manage');reply.header('Cache-Control','no-store');try{return (await pool.query('SELECT public.staff_waiver_assessment($1,$2,$3) result',[a.id,req.params.id,req.query.buyerPartyId])).rows[0].result}catch(e){fail(e)}});
}
}},[])}},async(req,reply)=>{
  const a=await actor(req,pool,verify);staff(a,'settings.manage');reply.header('Cache-Control','no-store');
  try{return (await pool.query('SELECT public.owner_configuration_catalogue($1,$2,$3) result',[a.id,req.params.kind,Number(req.query.offset??0)])).rows[0].result}catch(e){fail(e)}
 });

 app.get<{Params:{kind:string};Querystring:{offset?:string}}>('/api/v1/staff/master-data/:kind',{schema:{security,response:adminMasterResponses.masterList,params:kindParams(kinds),querystring:body({offset:{type:'string',pattern:'^[0-9]{1,6}$'}},[])}},async(req,reply)=>{
 const a=await actor(req,pool,verify);staff(a,'settings.manage');reply.header('Cache-Control','no-store');
 try{return (await pool.query('SELECT public.master_read($1,$2,$3) result',[a.id,req.params.kind,Number(req.query.offset??0)])).rows[0].result}catch(e){fail(e)}
 });
 app.post<{Params:{kind:string};Body:Category}>('/api/v1/staff/master-data/:kind/categories',{schema:{security,response:adminMasterResponses.categorySave,params:kindParams(categories),body:body({id:uuid,version:ver,code:{type:'string',pattern:'^[a-z][a-z0-9_-]{0,29}$'},name:str(100),parentId:uuid,active:{type:'boolean'},sortOrder:{type:'integer',minimum:0,maximum:100000},reason:str(1000)},['code','name','active','sortOrder','reason'])}},async req=>{
 const a=await actor(req,pool,verify);staff(a,'settings.manage');const b=req.body;
 return tx(pool,async c=>{try{return (await c.query('SELECT public.master_category_save($1,$2,$3,$4,$5,$6,$7,$8,$9,$10) result',[a.id,req.params.kind,b.id??null,b.version??null,b.code,b.name,b.parentId??null,b.active,b.sortOrder,b.reason])).rows[0].result}catch(e){fail(e)}});
 });
 app.post<{Body:{countryId:string;restrictionType:string;reason:string}}>('/api/v1/staff/master-data/country-restrictions',{schema:{security,response:adminMasterResponses.countryBlock,body:body({countryId:uuid,restrictionType:{type:'string',enum:['registration','investment','shipment_origin','shipment_destination','banking','all']},reason:str(1000)},['countryId','restrictionType','reason'])}},async req=>{
 const a=await actor(req,pool,verify);staff(a,'settings.manage');const b=req.body;
 return tx(pool,async c=>{try{return (await c.query('SELECT public.master_country_block($1,$2,$3,$4) result',[a.id,b.countryId,b.restrictionType,b.reason])).rows[0].result}catch(e){fail(e)}});
 });
 app.post<{Params:{id:string};Body:{version:number;reason:string}}>('/api/v1/staff/master-data/country-restrictions/:id/revoke',{schema:{security,response:adminMasterResponses.countryBlock,params:idParams,body:body({version:ver,reason:str(1000)},['version','reason'])}},async req=>{
 const a=await actor(req,pool,verify);staff(a,'settings.manage');const b=req.body;
 return tx(pool,async c=>{try{return (await c.query('SELECT public.master_country_revoke($1,$2,$3,$4) result',[a.id,req.params.id,b.version,b.reason])).rows[0].result}catch(e){fail(e)}});
 });
 app.post<{Body:Goods}>('/api/v1/staff/master-data/prohibited-goods',{schema:{security,response:adminMasterResponses.goodsSave,body:body({id:uuid,version:ver,name:str(200),active:{type:'boolean'},reason:str(1000)},['name','active','reason'])}},async req=>{
 const a=await actor(req,pool,verify);staff(a,'settings.manage');const b=req.body;
 return tx(pool,async c=>{try{return (await c.query('SELECT public.master_goods_save($1,$2,$3,$4,$5,$6) result',[a.id,b.id??null,b.version??null,b.name,b.active,b.reason])).rows[0].result}catch(e){fail(e)}});
 });
 app.get<{Querystring:{offset?:string}}>('/api/v1/staff/shareholders',{schema:{security,response:adminMasterResponses.shareholders,querystring:body({offset:{type:'string',pattern:'^(?:0|[1-9][0-9]{0,4}|100000)$'}},[])}},async(req,reply)=>{const a=await actor(req,pool,verify);staff(a,'settings.manage');reply.header('Cache-Control','no-store');try{return (await pool.query('SELECT public.owner_shareholder_read($1,$2) result',[a.id,Number(req.query.offset??0)])).rows[0].result}catch(e){fail(e)}});
 app.post<{Params:{id:string};Body:{version:number;status:string;reason:string}}>('/api/v1/staff/shareholders/:id',{schema:{security,response:adminMasterResponses.shareholderSave,params:idParams,body:body({version:{type:'integer',minimum:0,maximum:2147483647},status:{type:'string',enum:['active','suspended']},reason:str(1000)},['version','status','reason'])}},async req=>{const a=await actor(req,pool,verify);staff(a,'settings.manage');return tx(pool,async c=>{try{return (await c.query('SELECT public.owner_shareholder_save($1,$2,$3,$4,$5) result',[a.id,req.params.id,req.body.version,req.body.status,req.body.reason])).rows[0].result}catch(e){fail(e)}})});
 app.get<{Params:{id:string};Querystring:{buyerPartyId:string}}>('/api/v1/staff/listings/:id/waiver-assessment',{schema:{security,response:adminMasterResponses.waiverAssessment,params:idParams,querystring:body({buyerPartyId:uuid},['buyerPartyId'])}},async(req,reply)=>{const a=await actor(req,pool,verify);staff(a,'treasury.manage');reply.header('Cache-Control','no-store');try{return (await pool.query('SELECT public.staff_waiver_assessment($1,$2,$3) result',[a.id,req.params.id,req.query.buyerPartyId])).rows[0].result}catch(e){fail(e)}});
}
