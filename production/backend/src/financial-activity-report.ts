import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,ApiError,type Verify} from './auth.js';
import {validateActivityRange} from './listing-activity-report.js';
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const date={type:'string',pattern:'^[0-9]{4}-[0-9]{2}-[0-9]{2}$'},asOf={type:'string',format:'date-time'};
const count={type:'string',pattern:'^[0-9]+$'},signed={type:'string',pattern:'^-?[0-9]+$'};
const status={type:'string',enum:['proposed','approved','rejected','executed','cancelled']};
const requestType={type:'string',enum:['waiver_stand_in','overdue_fill','overrun_fill']};
const obj=(properties:Record<string,unknown>)=>({type:'object',additionalProperties:false,required:Object.keys(properties),properties});
const query=(properties:Record<string,unknown>)=>({type:'object',additionalProperties:false,required:['from','until'],properties:{from:date,until:date,...properties}});
const summary=obj({items:{type:'array',items:obj({kind:{type:'string'},journalCount:count,grossDebitCents:count,grossCreditCents:count,netCents:signed})},from:date,until:date,dateBasis:{type:'string',enum:['posted_at_utc']},reconciliationStatus:{type:'string',enum:['not_certified']},asOf});
const treasury=obj({items:{type:'array',items:obj({id:uuid,listingId:uuid,requestType,status,amountCents:count,createdAt:asOf})},nextCursor:{anyOf:[uuid,{type:'null'}]},dateBasis:{type:'string',enum:['created_at_utc']},statusBasis:{type:'string',enum:['current']},asOf});
type Query={from:string;until:string;status?:string;after?:string;limit?:string};
export function registerFinancialActivityReports(app:FastifyInstance,pool:Pool,verify:Verify){
 for(const isTreasury of [false,true]){
  app.get<{Querystring:Query}>(isTreasury?'/api/v1/staff/reports/treasury-activity':'/api/v1/staff/reports/financial-activity',{schema:{security:[{bearerAuth:[]}],querystring:query(isTreasury?{status,after:uuid,limit:{type:'string',pattern:'^([1-9]|[1-9][0-9]|100)$'}}:{}),response:{200:isTreasury?treasury:summary}}},async(req,reply)=>{
   reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'forbidden');
   const q=req.query;validateActivityRange(q.from,q.until);
   try{const r=isTreasury?await pool.query('SELECT public.staff_treasury_activity($1,$2::date,$3::date,$4,$5::uuid,$6) result',[a.id,q.from,q.until,q.status??null,q.after??null,Number(q.limit??100)]):await pool.query('SELECT public.staff_financial_activity($1,$2::date,$3::date) result',[a.id,q.from,q.until]);return r.rows[0].result}
   catch(e){const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'forbidden');if(code==='22023'||code==='22008')throw new ApiError(400,'invalid_request');throw e}
  });
 }
}
