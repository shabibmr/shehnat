import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,ApiError,type Verify} from './auth.js';
import {validateActivityRange} from './listing-activity-report.js';
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const date={type:'string',pattern:'^[0-9]{4}-[0-9]{2}-[0-9]{2}$'},asOf={type:'string',format:'date-time'};
const count={type:'string',pattern:'^[0-9]+$'},counts={type:'object',additionalProperties:count};
const appTypes=['identity_kyc','kyc_renewal','investor_registration','manager_registration'];
const statuses=['proposed','approved','rejected','executed','cancelled'],requestTypes=['waiver_stand_in','overdue_fill','overrun_fill'];
const obj=(properties:Record<string,unknown>)=>({type:'object',additionalProperties:false,required:Object.keys(properties),properties});
const query=(properties:Record<string,unknown>)=>({type:'object',additionalProperties:false,required:['from','until'],properties:{from:date,until:date,...properties}});
type Query={from:string;until:string;listingId?:string;applicationType?:string;status?:string};
type ExportRow={id:string;listingId:string;requestType:string;status:string;amountCents:string;createdAt:string};
// Date.parse accepts normalized invalid calendar dates (e.g. February 30).
function validExportDate(value:string){
 const day=value.slice(0,10);
 const parsed=Date.parse(day+'T00:00:00Z');
 return !day.startsWith('0000')&&Number.isFinite(parsed)&&new Date(parsed).toISOString().slice(0,10)===day;
}
export function treasuryExportCsv(rows:ExportRow[]){
 if(!Array.isArray(rows)||rows.length>1000)throw Error('invalid export size');
 const isUuid=(x:unknown)=>typeof x==='string'&&new RegExp(uuid.pattern).test(x);
 const lines=['id,listing_id,request_type,status,amount_cents,created_at'];
 for(const r of rows){
  if(!r||typeof r!=='object'||!isUuid(r.id)||!isUuid(r.listingId)||!requestTypes.includes(r.requestType)||!statuses.includes(r.status)||typeof r.amountCents!=='string'||!/^[0-9]+$/.test(r.amountCents)||typeof r.createdAt!=='string'||!/^\d{4}-\d{2}-\d{2}T[0-9:.]+(?:Z|[+-]\d{2}:\d{2})$/.test(r.createdAt)||!Number.isFinite(Date.parse(r.createdAt))||!validExportDate(r.createdAt))throw Error('invalid export row');
  lines.push([r.id,r.listingId,r.requestType,r.status,r.amountCents,r.createdAt].join(','));
 }
 return lines.join('\r\n')+'\r\n';
}
export function registerOperationalActivityReports(app:FastifyInstance,pool:Pool,verify:Verify){
 const routes=[
 {path:'operations-activity',schema:query({listingId:uuid}),response:obj({executionActions:counts,expenseCurrentStatuses:counts,amendmentActions:counts,incidentActions:counts,effectiveStepCurrentStatuses:counts,dateBasis:{type:'string',enum:['created_at_utc']},effectiveStepBasis:{type:'string',enum:['current_approved_shipments_created_in_window']},amendmentAware:{type:'boolean',enum:[true]},asOf}),sql:'SELECT public.staff_operations_activity($1,$2::date,$3::date,$4::uuid) result',filter:(q:Query)=>q.listingId??null,csv:false},
 {path:'compliance-activity',schema:query({applicationType:{type:'string',enum:appTypes}}),response:obj({applicationCurrentStatuses:counts,submissionCount:count,dateBasis:{type:'string',enum:['created_or_submitted_at_utc']},asOf}),sql:'SELECT public.staff_compliance_activity($1,$2::date,$3::date,$4) result',filter:(q:Query)=>q.applicationType??null,csv:false},
 {path:'treasury-activity-full.csv',schema:query({status:{type:'string',enum:statuses}}),response:{type:'string'},sql:'SELECT public.staff_treasury_export($1,$2::date,$3::date,$4) result',filter:(q:Query)=>q.status??null,csv:true}];
 for(const d of routes)app.get<{Querystring:Query}>('/api/v1/staff/reports/'+d.path,{schema:{security:[{bearerAuth:[]}],querystring:d.schema,response:{200:d.response}}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'forbidden');
  const q=req.query;validateActivityRange(q.from,q.until);
  try{const r=await pool.query(d.sql,[a.id,q.from,q.until,d.filter(q)]);const result=r.rows[0].result;
   if(!d.csv)return result;
   const bytes=treasuryExportCsv(result.items);reply.header('Content-Disposition','attachment; filename="treasury-activity.csv"').type('text/csv; charset=utf-8');return reply.send(bytes);
  }catch(e){const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'forbidden');if(code==='22023'||code==='22008')throw new ApiError(400,'invalid_request');if(code==='54000')throw new ApiError(409,'report_window_too_large');throw e}
 });
}
