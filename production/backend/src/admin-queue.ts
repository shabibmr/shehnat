import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,staff,ApiError,type Verify} from './auth.js';
import {apiErrorResponse} from './admin-read-contracts.js';
const string={type:'string'},nullableString={type:'string',nullable:true};
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const object=(properties:Record<string,unknown>,required=Object.keys(properties))=>({type:'object',properties,required,additionalProperties:false});
const errors=Object.fromEntries([400,401,403,409,429,500,503].map(status=>[status,apiErrorResponse]));
const response={200:object({items:{type:'array',items:object({id:uuid,subject_type:string,status:string,current_step_id:uuid,assigned_to:nullableString,version:{type:'integer'},requested_at:string,step_name:string,applicant_name:nullableString})},hasMore:{type:'boolean'},nextCursor:{...object({requestedAt:string,id:uuid}),nullable:true}}),...errors};
const types=['identity_kyc','investor_registration','manager_registration','kyc_renewal','listing_review','treasury_funding'];
const assignments=['all','mine','unassigned','other'];
// scope=broker limits the queue to Deal Broker work (migration 245).
const brokerTypes=['identity_kyc','manager_registration','kyc_renewal','listing_review'];
const querystring=object({scope:{type:'string',enum:['broker']},type:{type:'string',enum:types},assignment:{type:'string',enum:assignments},afterAt:{type:'string',format:'date-time',maxLength:40},afterId:uuid,limit:{type:'string',pattern:'^(?:[1-9]|[1-9][0-9]|100)$'}},[]);
interface Query{scope?:string;type?:string;assignment?:string;afterAt?:string;afterId?:string;limit?:string}
// Migration 075 uses exact PostgreSQL timestamptz and UUID keyset ordering.
const queueIdPattern=new RegExp(uuid.pattern);
function queueInstant(value:unknown):bigint{
 if(typeof value!=='string'||!/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,6})?(?:Z|[+-]\d{2}:\d{2})$/i.test(value)||!Number.isFinite(Date.parse(value)))
  throw Error('invalid approval queue projection');
 const y=Number(value.slice(0,4)),m=Number(value.slice(5,7)),d=Number(value.slice(8,10));
 const days=[31,y%4===0&&(y%100!==0||y%400===0)?29:28,31,30,31,30,31,31,30,31,30,31];
 if(y===0||m<1||m>12||d<1||d>days[m-1]||Number(value.slice(11,13))>23)
  throw Error('invalid approval queue projection');
 const fraction=/\.(\d+)(?:Z|[+-]\d{2}:\d{2})$/i.exec(value)?.[1]??'';
 return BigInt(Date.parse(value))*1000n+BigInt(fraction.padEnd(6,'0').slice(3));
}
export function validateApprovalQueuePage(value:unknown,limit:number,scope?:{actorId:string;query:Query}){
 const invalid=()=>{throw Error('invalid approval queue projection')};
 if(!value||typeof value!=='object'||Array.isArray(value)||!Number.isInteger(limit)||limit<1||limit>100)return invalid();
 const page=value as Record<string,unknown>;
 if(!Array.isArray(page.items)||page.items.length>limit||typeof page.hasMore!=='boolean'||(page.hasMore&&page.items.length!==limit))return invalid();
 const seen=new Set<string>();
 let previous:{instant:bigint;id:string}|undefined;
 if(scope?.query.afterAt!==undefined&&scope.query.afterId!==undefined)
  previous={instant:queueInstant(scope.query.afterAt),id:scope.query.afterId.toLowerCase()};
 for(const row of page.items){
  if(!row||typeof row!=='object'||Array.isArray(row)||typeof row.id!=='string'||!queueIdPattern.test(row.id)||
   typeof row.subject_type!=='string'||!types.includes(row.subject_type)||row.status!=='pending'||
   typeof row.current_step_id!=='string'||!queueIdPattern.test(row.current_step_id)||
   (row.assigned_to!==null&&(typeof row.assigned_to!=='string'||!queueIdPattern.test(row.assigned_to)))||
   typeof row.version!=='number'||!Number.isSafeInteger(row.version)||row.version<1||
   typeof row.step_name!=='string'||(row.applicant_name!==null&&typeof row.applicant_name!=='string'))return invalid();
  const id=row.id.toLowerCase(),instant=queueInstant(row.requested_at);
  if(seen.has(id)||(previous&&(instant<previous.instant||(instant===previous.instant&&id<=previous.id))))return invalid();
  if(scope){
   const assigned=row.assigned_to===null?null:row.assigned_to.toLowerCase(),actorId=scope.actorId.toLowerCase(),q=scope.query;
   if((q.scope==='broker'&&!brokerTypes.includes(row.subject_type))||(q.type!==undefined&&row.subject_type!==q.type)||
    (q.assignment==='mine'&&assigned!==actorId)||(q.assignment==='unassigned'&&assigned!==null)||
    (q.assignment==='other'&&(assigned===null||assigned===actorId)))return invalid();
  }
  seen.add(id);previous={instant,id};
 }
 const last=page.items[page.items.length-1];
 const cursor=page.nextCursor as Record<string,unknown>|null;
 if(page.hasMore?(!cursor||cursor.id!==last.id||cursor.requestedAt!==last.requested_at):cursor!==null)return invalid();
 return page;
}
export function registerAdminQueue(app:FastifyInstance,pool:Pool,verify:Verify){
 app.get<{Querystring:Query}>('/api/v1/staff/approval-queue',{schema:{security:[{bearerAuth:[]}],querystring,response}},async(req,reply)=>{
  const a=await actor(req,pool,verify);staff(a,'application.review');reply.header('Cache-Control','no-store');
  const q=req.query;
  if(Boolean(q.afterAt)!==Boolean(q.afterId))throw new ApiError(400,'invalid_request');
  try{const limit=Number(q.limit??100);return validateApprovalQueuePage((await pool.query(q.scope==='broker'?'SELECT public.staff_broker_approval_queue_page($1,$2,$3,$4,$5,$6) result':'SELECT public.staff_approval_queue_page($1,$2,$3,$4,$5,$6) result',[a.id,q.type??null,q.assignment??'all',q.afterAt??null,q.afterId??null,limit])).rows[0]?.result,limit,{actorId:a.id,query:q});}
  catch(e){const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'forbidden');if(code==='22023'||code==='22007'||code==='22008')throw new ApiError(400,'invalid_request');throw e;}
 });
}
