import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,customer,permission,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const security=[{bearerAuth:[]}],params={type:'object',required:['id'],properties:{id:uuid}};
export function registerFunding(app:FastifyInstance,pool:Pool,verify:Verify){
 for(const [route,source,perm] of [['/api/v1/me/listings/:id/deposit','manager','listing.create'],['/api/v1/listings/:id/contributions','investor','investment.create']] as const){
 app.post<{Params:{id:string};Body:{amountCents:string}}>(route,{schema:{security,params,body:{type:'object',additionalProperties:false,required:['amountCents'],properties:{amountCents:{type:'string',pattern:'^[1-9][0-9]{0,9}$'}}}}},async req=>{
 const a=await actor(req,pool,verify);customer(a);permission(a,perm);
 const key=req.headers['idempotency-key'];if(typeof key!=='string'||!/^[A-Za-z0-9_.:-]{1,100}$/.test(key))throw new ApiError(400,'idempotency_key_required');
 return tx(pool,async c=>{if(!(await c.query('SELECT internal_funding_enabled() enabled')).rows[0].enabled)throw new ApiError(503,'financial_execution_disabled');
 try{return (await c.query('SELECT fund_listing($1,$2,$3,$4,$5) result',[req.params.id,a.id,source,req.body.amountCents,key])).rows[0].result}catch(e){if((e as {code?:string}).code==='P0001')throw new ApiError(409,'funding_rejected');throw e}});
 });
 }
 app.get<{Params:{id:string}}>('/api/v1/listings/:id/funding',{schema:{security,params}},async req=>{
 const a=await actor(req,pool,verify);const p=customer(a);
 const r=await pool.query(`SELECT l.id,l.status,v.funding_target_cents::text target_cents,(s.raised_cents-s.refunded_cents)::text raised_cents,greatest(v.funding_target_cents-s.raised_cents+s.refunded_cents,0)::text remaining_cents,ceil(v.funding_target_cents::numeric*v.manager_capital_pct/100)::text manager_deposit_cents FROM listings l JOIN listing_versions v ON v.id=l.approved_version_id JOIN listing_capital_summary s ON s.listing_id=l.id WHERE l.id=$1 AND (l.manager_party_id=$2 OR (l.status='live' AND EXISTS(SELECT 1 FROM parties p JOIN party_roles r ON r.party_id=p.id AND r.role_code='investor' AND r.status='active' WHERE p.id=$2 AND p.kyc_status='approved' AND p.status='active')) OR EXISTS(SELECT 1 FROM contributions c WHERE c.listing_id=l.id AND c.party_id=$2))`,[req.params.id,p]);
 if(!r.rowCount)throw new ApiError(404,'not_found');return r.rows[0];
 });
}
