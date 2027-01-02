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
type Unit={id?:string;version?:number;code:string;name:string;active:boolean;reason:string};
type Port={id?:string;version?:number;code:string;name:string;countryId:string;active:boolean;reason:string};
type Country={id?:string;version?:number;iso2:string;iso3:string;name:string;phoneCode?:string;active:boolean;reason:string};
type Currency={id?:string;version?:number;code:string;name:string;symbol?:string;minorUnits:number;active:boolean;reason:string};
type Product={id?:string;version?:number;code:string;name:string;categoryId:string;unit:string;description?:string;hsCode?:string;grade?:string;packaging?:string;netWeightKg?:string;originCountryId?:string;shelfLifeDays?:number;storageConditions?:string;certificates?:string[];active:boolean;reason:string};
const productBody=body({id:uuid,version:ver,code:{type:'string',pattern:'^[a-z][a-z0-9_-]{0,29}$'},name:str(200),categoryId:uuid,unit:str(40),description:str(2000),hsCode:{type:'string',pattern:'^[0-9]{6,12}$'},grade:str(200),packaging:str(200),netWeightKg:{type:'string',pattern:'^(?=.*[1-9])[0-9]{1,9}(\\.[0-9]{1,3})?$'},originCountryId:uuid,shelfLifeDays:{type:'integer',minimum:1,maximum:3650},storageConditions:str(500),certificates:{type:'array',maxItems:20,items:str(100)},active:{type:'boolean'},reason:str(1000)},['code','name','categoryId','unit','active','reason']);
function fail(e:unknown):never{const err=e as {code?:string;message?:string};switch(err.code){case '42501':throw new ApiError(403,'forbidden');case 'P0002':throw new ApiError(404,'not_found');case '40001':case '23505':throw new ApiError(409,err.code==='23505'?'duplicate_master':'stale_version');case '22023':throw new ApiError(400,'invalid_request');case '23514':throw new ApiError(422,['category_cycle','active_children','invalid_parent','invalid_category','invalid_unit','port_country_mismatch','usd_required'].includes(err.message??'')?err.message!:'invalid_master');default:throw e}}
export function registerMasterData(app:FastifyInstance,pool:Pool,verify:Verify){
 const nullableString={type:'string',nullable:true};
 const catalogueRow={type:'object',additionalProperties:false,required:['id','code','revision','name','status','context','effective_from','effective_to'],properties:{id:uuid,code:{type:'string'},revision:ver,name:{type:'string'},status:{type:'string',enum:['draft','approved','published','retired']},context:nullableString,effective_from:nullableString,effective_to:nullableString}};
 const catalogueResponse={200:{type:'object',additionalProperties:false,required:['items','hasMore'],properties:{items:{type:'array',items:catalogueRow},hasMore:{type:'boolean'}}},...Object.fromEntries([400,401,403,404,409,422,429,500,503].map(status=>[status,apiErrorResponse]))};
 app.get<{Params:{kind:string};Querystring:{offset?:string}}>('/api/v1/staff/configuration/:kind',{schema:{security,response:catalogueResponse,params:kindParams(['financial-rules','approval-workflows','step-templates']),querystring:body({offset:{type:'string',pattern:'^(?:0|[1-9][0-9]{0,4}|100000)$'}},[])}},async(req,reply)=>{
  const a=await actor(req,pool,verify);staff(a,'settings.manage');reply.header('Cache-Control','no-store');
  try{return (await pool.query('SELECT public.owner_configuration_catalogue($1,$2,$3) result',[a.id,req.params.kind,Number(req.query.offset??0)])).rows[0].result}catch(e){fail(e)}
 })
 app.get<{Querystring:{q?:string;categoryId?:string;offset?:string}}>('/api/v1/staff/master-data/products',{schema:{security,response:adminMasterResponses.productList,querystring:body({q:{type:'string',maxLength:200},categoryId:uuid,offset:{type:'string',pattern:'^(?:0|[1-9][0-9]{0,4}|100000)$'}},[])}},async(req,reply)=>{
 const a=await actor(req,pool,verify);staff(a,'settings.manage');reply.header('Cache-Control','no-store');
 try{return (await pool.query('SELECT public.product_read($1,$2,$3,$4) result',[a.id,req.query.q??null,req.query.categoryId??null,Number(req.query.offset??0)])).rows[0].result}catch(e){fail(e)}
 });
 app.post<{Body:Product}>('/api/v1/staff/master-data/products',{schema:{security,response:adminMasterResponses.productSave,body:productBody}},async req=>{
 const a=await actor(req,pool,verify);staff(a,'settings.manage');const {id,version,reason,...fields}=req.body;
 return tx(pool,async c=>{try{return (await c.query('SELECT public.product_save($1,$2,$3,$4::jsonb,$5) result',[a.id,id??null,version??null,JSON.stringify(fields),reason])).rows[0].result}catch(e){fail(e)}});
 });
 app.get('/api/v1/staff/master-data/units',{schema:{security,response:adminMasterResponses.unitList}},async(req,reply)=>{
 const a=await actor(req,pool,verify);staff(a,'settings.manage');reply.header('Cache-Control','no-store');
 try{return (await pool.query('SELECT public.unit_read($1) result',[a.id])).rows[0].result}catch(e){fail(e)}
 });
 app.post<{Body:Unit}>('/api/v1/staff/master-data/units',{schema:{security,response:adminMasterResponses.unitSave,body:body({id:uuid,version:ver,code:{type:'string',pattern:'^[a-z][a-z0-9_-]{0,29}$'},name:str(40),active:{type:'boolean'},reason:str(1000)},['code','name','active','reason'])}},async req=>{
 const a=await actor(req,pool,verify);staff(a,'settings.manage');const b=req.body;
 return tx(pool,async c=>{try{return (await c.query('SELECT public.unit_save($1,$2,$3,$4,$5,$6,$7) result',[a.id,b.id??null,b.version??null,b.code,b.name,b.active,b.reason])).rows[0].result}catch(e){fail(e)}});
 });
 app.get('/api/v1/staff/master-data/ports',{schema:{security,response:adminMasterResponses.portList}},async(req,reply)=>{
 const a=await actor(req,pool,verify);staff(a,'settings.manage');reply.header('Cache-Control','no-store');
 try{return (await pool.query('SELECT public.port_read($1) result',[a.id])).rows[0].result}catch(e){fail(e)}
 });
 app.post<{Body:Port}>('/api/v1/staff/master-data/ports',{schema:{security,response:adminMasterResponses.portSave,body:body({id:uuid,version:ver,code:{type:'string',pattern:'^[A-Z]{2}[A-Z2-9]{3}$'},name:str(100),countryId:uuid,active:{type:'boolean'},reason:str(1000)},['code','name','countryId','active','reason'])}},async req=>{
 const a=await actor(req,pool,verify);staff(a,'settings.manage');const b=req.body;
 return tx(pool,async c=>{try{return (await c.query('SELECT public.port_save($1,$2,$3,$4,$5,$6,$7,$8) result',[a.id,b.id??null,b.version??null,b.code,b.name,b.countryId,b.active,b.reason])).rows[0].result}catch(e){fail(e)}});
 });
 app.get('/api/v1/staff/master-data/countries',{schema:{security,response:adminMasterResponses.countryList}},async(req,reply)=>{
 const a=await actor(req,pool,verify);staff(a,'settings.manage');reply.header('Cache-Control','no-store');
 try{return (await pool.query('SELECT public.country_read($1) result',[a.id])).rows[0].result}catch(e){fail(e)}
 });
 app.post<{Body:Country}>('/api/v1/staff/master-data/countries',{schema:{security,response:adminMasterResponses.countrySave,body:body({id:uuid,version:ver,iso2:{type:'string',pattern:'^[A-Z]{2}$'},iso3:{type:'string',pattern:'^[A-Z]{3}$'},name:str(150),phoneCode:{type:'string',pattern:'^\\+[0-9]{1,4}(-[0-9]{1,4})?$'},active:{type:'boolean'},reason:str(1000)},['iso2','iso3','name','active','reason'])}},async req=>{
 const a=await actor(req,pool,verify);staff(a,'settings.manage');const b=req.body;
 return tx(pool,async c=>{try{return (await c.query('SELECT public.country_save($1,$2,$3,$4,$5,$6,$7,$8,$9) result',[a.id,b.id??null,b.version??null,b.iso2,b.iso3,b.name,b.phoneCode??null,b.active,b.reason])).rows[0].result}catch(e){fail(e)}});
 });
 app.get('/api/v1/staff/master-data/currencies',{schema:{security,response:adminMasterResponses.currencyList}},async(req,reply)=>{
 const a=await actor(req,pool,verify);staff(a,'settings.manage');reply.header('Cache-Control','no-store');
 try{return (await pool.query('SELECT public.currency_read($1) result',[a.id])).rows[0].result}catch(e){fail(e)}
 });
 app.post<{Body:Currency}>('/api/v1/staff/master-data/currencies',{schema:{security,response:adminMasterResponses.currencySave,body:body({id:uuid,version:ver,code:{type:'string',pattern:'^[A-Z]{3}$'},name:str(100),symbol:str(8),minorUnits:{type:'integer',minimum:0,maximum:4},active:{type:'boolean'},reason:str(1000)},['code','name','minorUnits','active','reason'])}},async req=>{
 const a=await actor(req,pool,verify);staff(a,'settings.manage');const b=req.body;
 return tx(pool,async c=>{try{return (await c.query('SELECT public.currency_save($1,$2,$3,$4,$5,$6,$7,$8,$9) result',[a.id,b.id??null,b.version??null,b.code,b.name,b.symbol??null,b.minorUnits,b.active,b.reason])).rows[0].result}catch(e){fail(e)}});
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
 app.post<{Params:{id:string};Body:{kind:string;amountCents:string;effectiveDate:string;reason:string}}>('/api/v1/staff/shareholders/:id/capital',{schema:{security,response:adminMasterResponses.equityCapitalRecord,params:idParams,body:body({kind:{type:'string',enum:['opening_balance','contribution','withdrawal','adjustment']},amountCents:{type:'string',pattern:'^-?[1-9][0-9]{0,17}$'},effectiveDate:{type:'string',format:'date'},reason:str(1000)},['kind','amountCents','effectiveDate','reason'])}},async req=>{const a=await actor(req,pool,verify);staff(a,'settings.manage');return tx(pool,async c=>{try{return (await c.query('SELECT public.owner_equity_capital_record($1,$2,$3,$4,$5,$6) result',[a.id,req.params.id,req.body.kind,req.body.amountCents,req.body.effectiveDate,req.body.reason])).rows[0].result}catch(e){fail(e)}})});
 app.get<{Params:{id:string};Querystring:{buyerPartyId:string}}>('/api/v1/staff/listings/:id/waiver-assessment',{schema:{security,response:adminMasterResponses.waiverAssessment,params:idParams,querystring:body({buyerPartyId:uuid},['buyerPartyId'])}},async(req,reply)=>{const a=await actor(req,pool,verify);staff(a,'treasury.manage');reply.header('Cache-Control','no-store');try{return (await pool.query('SELECT public.staff_waiver_assessment($1,$2,$3) result',[a.id,req.params.id,req.query.buyerPartyId])).rows[0].result}catch(e){fail(e)}});
}
