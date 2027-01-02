import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,ApiError,type Verify} from './auth.js';
import {apiErrorResponse} from './admin-read-contracts.js';
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const object=(properties:Record<string,unknown>,required=Object.keys(properties))=>({type:'object',properties,required,additionalProperties:false});
const response={201:object({exportId:uuid,exportedAt:{type:'string'}}),...Object.fromEntries([400,401,403,429,500,503].map(s=>[s,apiErrorResponse]))};
type Body={report:string;format:'pdf'|'xlsx';rows:number;entityId?:string};
/** Admin builds PDF and Excel files from reads the staff member already has; this records each one. */
export function registerStaffExports(app:FastifyInstance,pool:Pool,verify:Verify){
 app.post<{Body:Body}>('/api/v1/staff/exports',{schema:{security:[{bearerAuth:[]}],response,body:object({report:{type:'string',pattern:'^[a-z]+(-[a-z]+)*$',maxLength:60},
  format:{type:'string',enum:['pdf','xlsx']},rows:{type:'integer',minimum:0,maximum:10000},entityId:uuid},['report','format','rows'])}},async(req,reply)=>{
  const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'staff_required');reply.header('Cache-Control','no-store');const b=req.body;
  try{const r=(await pool.query('SELECT public.staff_record_export($1,$2,$3,$4,$5) result',[a.id,b.report,b.format,b.rows,b.entityId??null])).rows[0].result;return reply.code(201).send(r);}
  catch(e){const code=(e as {code?:string}|null)?.code;if(code==='42501')throw new ApiError(403,'forbidden');if(code==='22023')throw new ApiError(400,'invalid_request');throw e;}
 });
}
