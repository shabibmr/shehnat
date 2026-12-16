import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,staff,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
import {apiErrorResponse} from './admin-read-contracts.js';
import {decodeConfigurationProposalHistory} from './configuration-proposal-history.js';
import {decodeCommandOutcome} from './configuration-command-outcome.js';
const security=[{bearerAuth:[]}];
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const version={type:'integer',minimum:1,maximum:2147483647};
const str=(max:number)=>({type:'string',minLength:1,maxLength:max});
const obj=(properties:Record<string,unknown>,required=Object.keys(properties))=>({type:'object',additionalProperties:false,properties,required});
const nullable=(schema:Record<string,unknown>)=>({...schema,nullable:true});
const noAuthority={type:'boolean',enum:[false]};
const bps={type:'integer',minimum:0,maximum:10000};
const waiver={type:'integer',minimum:1,maximum:10000};
const settings=obj({shareholderShareBps:bps,waiverStandInBps:waiver,reserveShareBps:bps});
const change=obj({key:{type:'string',enum:['shareholderShareBps','waiverStandInBps']},before:bps,after:bps});
const review=obj({id:uuid,reviewerId:uuid,proposalRevision:version,decision:{type:'string',enum:['approve','reject','return']},reason:str(1000),createdAt:{type:'string'}});
const historyRow=obj({id:uuid,revision:version,proposerId:uuid,baseId:uuid,baseRevision:version,supersedesId:nullable(uuid),correctionId:nullable(uuid),before:settings,after:settings,changes:{type:'array',items:change,minItems:1,maxItems:2},reason:str(1000),createdAt:{type:'string'},review:nullable(review),executionAuthority:noAuthority,publicationAuthority:noAuthority});
const baseline=obj({id:uuid,revision:version,settings});
const currentResponse=obj({baseline:nullable(baseline),reason:{type:'string',nullable:true,enum:['no_approved_rule','ambiguous_approved_rule','unsupported_rule_parameters',null]},publicationAuthority:noAuthority});
const receipt=obj({id:uuid,revision:version,executionAuthority:noAuthority});
const responses=(success:Record<string,unknown>)=>({200:success,...Object.fromEntries([400,401,403,404,409,429,500,503].map(status=>[status,apiErrorResponse]))});
const proposalBody=obj({requestId:uuid,baseId:uuid,baseRevision:version,changes:{...obj({shareholderShareBps:bps,waiverStandInBps:waiver},[]),minProperties:1},reason:str(1000),supersedesId:nullable(uuid)});
type Proposal={requestId:string;baseId:string;baseRevision:number;changes:{shareholderShareBps?:number;waiverStandInBps?:number};reason:string;supersedesId:string|null};
function fail(e:unknown):never{switch((e as {code?:string})?.code){case '42501':throw new ApiError(403,'forbidden');case 'P0002':throw new ApiError(404,'not_found');case '40001':throw new ApiError(409,'stale_version');case '23505':throw new ApiError(409,'configuration_request_conflict');case '22023':case '22P02':case '23514':throw new ApiError(400,'invalid_request');default:throw e}}
function decodeCurrent(v:unknown){
 if(!v||typeof v!=='object'||Array.isArray(v))throw Error('invalid configuration baseline');
 const r=v as Record<string,unknown>;
 if(r.publicationAuthority!==false)throw Error('invalid configuration authority');
 if(r.baseline===null){if(typeof r.reason!=='string'||!['no_approved_rule','ambiguous_approved_rule','unsupported_rule_parameters'].includes(r.reason))throw Error('invalid configuration baseline reason');return {baseline:null,reason:r.reason,publicationAuthority:false};}
 if(r.reason!==null||!r.baseline||typeof r.baseline!=='object'||Array.isArray(r.baseline))throw Error('invalid configuration baseline');
 const b=r.baseline as Record<string,unknown>,s=b.settings as Record<string,unknown>|null;
 const exact=(n:unknown,min:number,max:number)=>typeof n==='number'&&Number.isInteger(n)&&n>=min&&n<=max;
 if(typeof b.id!=='string'||!new RegExp(uuid.pattern).test(b.id)||!exact(b.revision,1,2147483647)||!s||!exact(s.shareholderShareBps,0,10000)||!exact(s.waiverStandInBps,1,10000)||!exact(s.reserveShareBps,0,10000)||Number(s.shareholderShareBps)+Number(s.reserveShareBps)!==10000)throw Error('invalid configuration baseline');
 return {baseline:{id:b.id,revision:b.revision,settings:{shareholderShareBps:s.shareholderShareBps,waiverStandInBps:s.waiverStandInBps,reserveShareBps:s.reserveShareBps}},reason:null,publicationAuthority:false};
}
function bindProposalReceipt(actorId:string,b:Proposal,raw:unknown){
    const decoded=decodeConfigurationProposalHistory({items:[{...raw as Record<string,unknown>,review:null,correctionId:null,publicationAuthority:false}],nextCursor:null},null,1).items[0];
    if(!decoded||decoded.proposerId!==actorId.toLowerCase()||decoded.baseId!==b.baseId.toLowerCase()||decoded.baseRevision!==b.baseRevision||decoded.supersedesId!==(b.supersedesId?.toLowerCase()??null)||decoded.reason!==b.reason.trim()||Object.entries(b.changes).some(([key,value])=>decoded.after[key as keyof typeof decoded.after]!==value)||decoded.changes.some(c=>!Object.hasOwn(b.changes,c.key)))throw Error('invalid configuration proposal receipt binding');
    return {id:decoded.id,revision:decoded.revision,executionAuthority:false};
}
const outcomeResponse=obj({state:{type:'string',enum:['recorded','not_observed']},receipt:nullable(receipt),publicationAuthority:noAuthority});
export function registerConfigurationProposals(app:FastifyInstance,pool:Pool,verify:Verify){
 const root='/api/v1/staff/configuration/proposals';
 app.get(root+'/baseline',{schema:{security,response:responses(currentResponse)}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);staff(a,'settings.manage');
  try{return decodeCurrent((await pool.query('SELECT public.configuration_candidate_current($1) result',[a.id])).rows[0].result)}catch(e){fail(e)}
 });
 app.get<{Querystring:{after?:string;limit?:string}}>(root,{schema:{security,querystring:obj({after:uuid,limit:{type:'string',pattern:'^(?:[1-9]|[1-9][0-9]|100)$'}},[]),response:responses(obj({items:{type:'array',items:historyRow,maxItems:100},nextCursor:nullable(uuid)}))}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);staff(a,'settings.manage');const after=req.query.after??null,limit=Number(req.query.limit??50);
  try{return decodeConfigurationProposalHistory((await pool.query('SELECT public.configuration_candidate_history($1,$2,$3) result',[a.id,after,limit])).rows[0].result,after,limit)}catch(e){fail(e)}
 });
 app.post<{Body:Proposal}>(root,{schema:{security,body:proposalBody,response:responses(receipt)}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);staff(a,'settings.manage');const b=req.body;
  return tx(pool,async c=>{
   try{
    const r=(await c.query('SELECT public.configuration_candidate_propose($1,$2,$3,$4,$5,$6,$7) result',[a.id,b.requestId,b.baseId,b.baseRevision,b.changes,b.reason,b.supersedesId])).rows[0].result;
    return bindProposalReceipt(a.id,b,r);
   }catch(e){fail(e)}
  });
 });
 // Reconciliation cannot create a proposal. Not observed does not release the request key.
 app.post<{Body:Proposal}>(root+'/reconcile',{schema:{security,body:proposalBody,response:responses(outcomeResponse)}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);staff(a,'settings.manage');const b=req.body;
  try{const raw=(await pool.query('SELECT public.configuration_candidate_proposal_outcome($1,$2,$3,$4,$5,$6,$7) result',[a.id,b.requestId,b.baseId,b.baseRevision,b.changes,b.reason,b.supersedesId])).rows[0].result;
   return {...decodeCommandOutcome(raw,r=>bindProposalReceipt(a.id,b,r)),publicationAuthority:false};
  }catch(e){fail(e)}
 });
 // No review or publication endpoint until independent authority is established.
}
