import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,ApiError,type Verify} from './auth.js';
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const date={type:'string',pattern:'^[0-9]{4}-[0-9]{2}-[0-9]{2}$'};
const statuses=['draft','in_review','returned','rejected','awaiting_terms','approved','live','withdrawn','cancelled','completed'];
const status={type:'string',enum:statuses};
const nullableUuid={anyOf:[uuid,{type:'null'}]};
const dateTime={type:'string',format:'date-time'};
const item={type:'object',additionalProperties:false,required:['id','status','createdAt','approvedVersionId'],properties:{id:uuid,status,createdAt:dateTime,approvedVersionId:nullableUuid}};
const pageSchema={type:'object',additionalProperties:false,required:['items','nextCursor','asOf','statusBasis','dateBasis'],properties:{items:{type:'array',items:item},nextCursor:nullableUuid,asOf:dateTime,statusBasis:{type:'string',enum:['current']},dateBasis:{type:'string',enum:['created_at_utc']}}};
const querystring={type:'object',additionalProperties:false,required:['from','until'],properties:{from:date,until:date,status,after:uuid,limit:{type:'string',pattern:'^([1-9]|[1-9][0-9]|100)$'}}};
type Query={from:string;until:string;status?:string;after?:string;limit?:string};
type Row={id:string;status:string;createdAt:string;approvedVersionId:string|null};
type Page={items:Row[];nextCursor:string|null;asOf:string;statusBasis:'current';dateBasis:'created_at_utc'};
export function validateActivityRange(from:string,until:string){
 const parse=(v:string)=>{if(!/^\d{4}-\d{2}-\d{2}$/.test(v))throw new ApiError(400,'invalid_request');const t=Date.parse(v+'T00:00:00Z');if(!Number.isFinite(t)||new Date(t).toISOString().slice(0,10)!==v||v.startsWith('0000'))throw new ApiError(400,'invalid_request');return t};
 const days=(parse(until)-parse(from))/86400000;if(days<=0||days>366)throw new ApiError(400,'invalid_request');
}
function validExportDate(value:string){
 const day=value.slice(0,10);const parsed=Date.parse(day+'T00:00:00Z');
 return !day.startsWith('0000')&&Number.isFinite(parsed)&&new Date(parsed).toISOString().slice(0,10)===day;
}
export function listingActivityCsv(rows:readonly Row[]){
 if(!Array.isArray(rows)||rows.length>100)throw Error('invalid export size');
 // Fixed machine fields only. Reject arbitrary/formula-bearing content before export.
 const isUuid=(v:unknown)=>typeof v==='string'&&new RegExp(uuid.pattern).test(v);
 const lines=['id,status,created_at,approved_version_id'];
 for(const r of rows){
  if(!r||typeof r!=='object'||!isUuid(r.id)||!statuses.includes(r.status)||typeof r.createdAt!=='string'||!/^\d{4}-\d{2}-\d{2}T[0-9:.]+(?:Z|[+-]\d{2}:\d{2})$/.test(r.createdAt)||!Number.isFinite(Date.parse(r.createdAt))||!validExportDate(r.createdAt)||(r.approvedVersionId!==null&&!isUuid(r.approvedVersionId)))throw Error('invalid export row');
  lines.push([r.id,r.status,r.createdAt,r.approvedVersionId??''].join(','));
 }
 return lines.join('\r\n')+'\r\n';
}
export function registerListingActivityReport(app:FastifyInstance,pool:Pool,verify:Verify){
 for(const own of [false,true]){
  const path=own?'/api/v1/me/reports/listing-activity':'/api/v1/staff/reports/listing-activity';
  for(const csv of [false,true]){
   app.get<{Querystring:Query}>(path+(csv?'.csv':''),{schema:{security:[{bearerAuth:[]}],querystring,response:{200:csv?{type:'string'}:pageSchema}}},async(req,reply)=>{
    reply.header('Cache-Control','no-store');
    const a=await actor(req,pool,verify);if(a.account_type!==(own?'customer':'staff'))throw new ApiError(403,'forbidden');
    const q=req.query;validateActivityRange(q.from,q.until);
    let page:Page;
    try{const r=await pool.query<{result:Page}>('SELECT public.listing_activity_report($1,$2,$3::date,$4::date,$5,$6::uuid,$7) result',[a.id,own,q.from,q.until,q.status??null,q.after??null,Number(q.limit??100)]);page=r.rows[0].result}
    catch(e){const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'forbidden');if(code==='22023'||code==='22008')throw new ApiError(400,'invalid_request');throw e}
    if(!csv)return page;
    if(page.nextCursor!==null){if(!new RegExp(uuid.pattern).test(page.nextCursor))throw Error('invalid cursor');reply.header('X-Next-Cursor',page.nextCursor)}
    reply.header('Content-Disposition','attachment; filename="listing-activity-page.csv"').type('text/csv; charset=utf-8');
    return reply.send(listingActivityCsv(page.items));
   });
  }
 }
}
