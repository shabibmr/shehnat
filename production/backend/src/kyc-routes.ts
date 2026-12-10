import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,customer,permission,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
import {decodeEvidence,encryptSnapshot,evidenceStore,type EvidenceStore} from './kyc-evidence.js';
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const str=(max:number)=>({type:'string',minLength:1,maxLength:max});
const body=(properties:Record<string,unknown>,required:string[])=>({type:'object',additionalProperties:false,properties,required});
const security=[{bearerAuth:[]}];
const params={type:'object',required:['id'],properties:{id:uuid}};
interface Upload{documentType:string;mimeType:string;filename:string;base64:string}
interface Submit{version:number;dateOfBirth:string;nationalityId:string;residenceId:string;occupation:string;sourceOfFunds:string;idType:string;idNumber:string;documentVersionIds:string[];acknowledged:boolean}
export function registerKycRoutes(app:FastifyInstance,pool:Pool,verify:Verify,store:EvidenceStore|undefined=evidenceStore()){
 app.post<{Body:Upload}>('/api/v1/me/documents',{bodyLimit:7100000,schema:{security,body:body({documentType:{type:'string',enum:['photo_id','proof_of_address','trading_profile','listing_evidence']},mimeType:{type:'string',enum:['application/pdf','image/jpeg','image/png']},filename:str(200),base64:str(6990508)},['documentType','mimeType','filename','base64'])},config:{rateLimit:{max:8,timeWindow:'1 minute'}}},async(req,reply)=>{
 const a=await actor(req,pool,verify);permission(a,'application.submit');customer(a);
 if(!store)throw new ApiError(503,'document_storage_unavailable');
 const data=decodeEvidence(req.body.base64,req.body.mimeType);
 const saved=await store.save(data,req.body.mimeType);
 try{
 const result=await tx(pool,async c=>{
 try{return (await c.query('SELECT public.kyc_upload_evidence($1,$2,$3,$4,$5,$6,$7,$8) result',[a.id,req.body.documentType,req.body.filename.replace(/[\\/\x00-\x1f]/g,'_'),req.body.mimeType,data.length,saved.sha256,saved.storageKey,saved.keyId])).rows[0].result}
 catch(e){const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'forbidden');if(code==='22023')throw new ApiError(400,'invalid_evidence_metadata');throw e}

 });return reply.code(201).send(result);
 }catch(e){/* Orphaned encrypted objects require controlled reconciliation; do not delete on ambiguous commit. */throw e}
 });
 app.post<{Params:{id:string};Body:Submit}>('/api/v1/me/applications/:id/submit',{schema:{security,params,body:body({version:{type:'integer',minimum:1},dateOfBirth:{type:'string',pattern:'^[0-9]{4}-[0-9]{2}-[0-9]{2}$'},nationalityId:uuid,residenceId:uuid,occupation:str(200),sourceOfFunds:str(200),idType:{type:'string',enum:['passport','national_id','drivers_licence','residence_permit']},idNumber:str(200),documentVersionIds:{type:'array',items:uuid,minItems:2,maxItems:2,uniqueItems:true},acknowledged:{type:'boolean',const:true}},['version','dateOfBirth','nationalityId','residenceId','occupation','sourceOfFunds','idType','idNumber','documentVersionIds','acknowledged'])}},async req=>{
 const a=await actor(req,pool,verify);permission(a,'application.submit');customer(a);const b=req.body;
 const dob=new Date(b.dateOfBirth+'T00:00:00Z');if(!Number.isFinite(dob.getTime())||dob.toISOString().slice(0,10)!==b.dateOfBirth)throw new ApiError(400,'invalid_birth_date');
 const encrypted=encryptSnapshot(b);
 return tx(pool,async c=>{
 try{return (await c.query('SELECT public.kyc_submit_identity($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13) result',[a.id,req.params.id,b.version,b.dateOfBirth,b.nationalityId,b.residenceId,b.occupation,b.sourceOfFunds,b.documentVersionIds,b.acknowledged,encrypted.bytes,encrypted.keyId,encrypted.hash])).rows[0].result}
 catch(e){const err=e as {code?:string;message?:string};if(err.code==='42501')throw new ApiError(403,'forbidden');if(err.code==='P0002')throw new ApiError(404,'not_found');if(err.code==='40001')throw new ApiError(409,err.message==='invalid_party_state'?'invalid_party_state':'invalid_application_state');if(err.code==='23514')throw new ApiError(422,err.message==='required_evidence_missing'?'required_evidence_missing':'kyc_eligibility_failed');if(err.code==='P0001')throw new ApiError(503,'kyc_workflow_unavailable');if(err.code==='22023')throw new ApiError(400,'invalid_submission');throw e}

 });
 });
}
