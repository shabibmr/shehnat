import {createRemoteJWKSet,jwtVerify,customFetch} from 'jose';
import type {Pool} from 'pg';
import type {FastifyRequest} from 'fastify';
import type {Config} from './config.js';
export interface Identity {issuer:string;subject:string;email?:string;emailVerified:boolean;requireStaffMfa?:boolean;secondFactor?:string}
export interface Actor {id:string;account_type:string;party_id:string|null;permissions:string[]}
export class ApiError extends Error {constructor(public statusCode:number,public code:string){super(code)}}
export type Verify=(token:string)=>Promise<Identity>;
class KeyServiceUnavailable extends Error {}
export function verifier(c:Config):Verify{
 const jwks=createRemoteJWKSet(new URL(c.jwksUrl),{[customFetch]:async(url,options)=>{
  try{
   const response=await fetch(url,options);
   if(response.status!==200)throw new KeyServiceUnavailable();
   // Validate the trusted key service response before JOSE caches it. Do not
   // classify an attacker-controlled token/header as a key service outage.
   const document:unknown=await response.clone().json();
   if(!document||typeof document!=='object'||!('keys' in document)||!Array.isArray(document.keys)||!document.keys.every((key:unknown)=>key!==null&&typeof key==='object'&&!Array.isArray(key)&&'kty' in key&&typeof key.kty==='string'))throw new KeyServiceUnavailable();
   return response;
  }catch{throw new KeyServiceUnavailable()}
 }});
 return async token=>{try{
 const {payload:p}=await jwtVerify(token,jwks,{issuer:c.issuer,audience:c.audience,algorithms:['RS256','ES256'],requiredClaims:['sub','iat','exp']});
 const now=Date.now()/1000;
 if(typeof p.sub!=='string'||!p.sub||p.sub.length>255||typeof p.iat!=='number'||!Number.isFinite(p.iat)||typeof p.exp!=='number'||!Number.isFinite(p.exp)||p.iat<0||p.exp<=p.iat||p.iat>now+30||now-p.iat>900)throw Error('token age');
 // auth_time is the provider's authentication instant, not the refreshed
 // token's issue time. Validate it when supplied without treating freshness
 // as provider-side revocation or inventing a maximum login session age.
 if(p.auth_time!==undefined&&(typeof p.auth_time!=='number'||!Number.isFinite(p.auth_time)||p.auth_time<0||p.auth_time>p.iat))throw Error('authentication time');
 const firebase=p.firebase as {sign_in_second_factor?:unknown}|undefined;
 return {requireStaffMfa:c.requireStaffMfa===true,secondFactor:typeof firebase?.sign_in_second_factor==='string'?firebase.sign_in_second_factor:undefined,issuer:c.issuer,subject:p.sub,email:typeof p.email==='string'?p.email:undefined,emailVerified:p.email_verified===true};
 }catch(error){
  if(error instanceof KeyServiceUnavailable||['ERR_JWKS_TIMEOUT','ERR_JWKS_INVALID','ERR_JWK_INVALID'].includes((error as {code?:string})?.code??''))throw new ApiError(503,'authentication_unavailable');
  throw new ApiError(401,'invalid_token')
 }};
}
export async function identity(req:FastifyRequest,verify:Verify){
 const h=req.headers.authorization;if(typeof h!=='string'||h.length>8192||!/^Bearer [^\s,]+$/.test(h))throw new ApiError(401,'authentication_required');
 return verify(h.slice(7));
}
export async function actor(req:FastifyRequest,pool:Pool,verify:Verify):Promise<Actor>{
 const i=await identity(req,verify);
 const r=await pool.query(`SELECT u.id,u.account_type,p.id party_id,coalesce(array_agg(DISTINCT pm.code) FILTER(WHERE pm.code IS NOT NULL),'{}') permissions FROM users u LEFT JOIN parties p ON p.user_id=u.id LEFT JOIN user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL LEFT JOIN roles ro ON ro.id=ur.role_id AND ro.is_active LEFT JOIN role_permissions rp ON rp.role_id=ro.id LEFT JOIN permissions pm ON pm.id=rp.permission_id WHERE u.oidc_issuer=$1 AND u.oidc_subject=$2 AND u.status='active' GROUP BY u.id,p.id`,[i.issuer,i.subject]).catch(() => {
  // Current role and suspension checks are required on every request.
  throw new ApiError(503,'authentication_unavailable');
 });
 // Reject inconsistent adapter results before interpreting absence or permissions.
 if(r.rowCount===0&&r.rows.length===0)throw new ApiError(403,'account_not_active');
 if(r.rowCount!==1||r.rows.length!==1)throw new ApiError(503,'authentication_unavailable');
 const row=r.rows[0];
 if(!row||typeof row!=='object'||Array.isArray(row))throw new ApiError(503,'authentication_unavailable');
 const {id,account_type,party_id,permissions}=row;
 // SQL returns a distinct text array. Never authorize through string.includes
 // or an unexpected account type; do not propagate surplus adapter fields.
 if(typeof id!=='string'||!id.trim()||(account_type!=='customer'&&account_type!=='staff')||!Array.isArray(permissions)||!permissions.every((p:unknown)=>typeof p==='string'&&p.length>0&&p.trim()===p)||new Set(permissions).size!==permissions.length)throw new ApiError(503,'authentication_unavailable');
 if(party_id!=null&&(typeof party_id!=='string'||!party_id.trim()))throw new ApiError(503,'authentication_unavailable');
 if(account_type==='staff'&&i.requireStaffMfa&&i.secondFactor!=='totp')throw new ApiError(403,'staff_mfa_required');
 return {id,account_type,party_id:party_id??null,permissions:[...permissions]};
}
export function permission(a:Actor,p:string){if(!a.permissions.includes(p))throw new ApiError(403,'forbidden')}
export function customer(a:Actor){if(a.account_type!=='customer'||!a.party_id)throw new ApiError(403,'customer_required');return a.party_id}
export function staff(a:Actor,p:string){if(a.account_type!=='staff')throw new ApiError(403,'staff_required');permission(a,p)}

// Only the verified caller's own identity can be inspected. Never accept
// an issuer or subject from a request body or query parameter.
export async function registrationEligibility(req:FastifyRequest,pool:Pool,verify:Verify){
 const i=await identity(req,verify);
 if(!i.emailVerified||!i.email||i.email.length>254||!i.email.includes('@'))throw new ApiError(403,'verified_email_required');
 const r=await pool.query('SELECT 1 FROM users WHERE oidc_issuer=$1 AND oidc_subject=$2 LIMIT 1',[i.issuer,i.subject]);
 // Only a consistent empty result establishes eligibility. Never interpret
 // an unknown or malformed adapter result as permission to register.
 if(r.rowCount===0&&r.rows.length===0)return {eligible:true};
 if(r.rowCount===1&&r.rows.length===1)return {eligible:false};
 throw new ApiError(503,'authentication_unavailable');
}

/** Current eligible identity binding after an ambiguous registration response.
 * Not a historical receipt or financial authorization. HTTP exposure is coordinated separately.
 */
export async function recoverRegistrationOutcome(req:FastifyRequest,pool:Pool,verify:Verify):Promise<{userId:string;partyId:string}>{
 const i=await identity(req,verify);
 if(!i.emailVerified||!i.email||i.email.length>254||!i.email.includes('@'))throw new ApiError(403,'verified_email_required');
 const r=await pool.query(`SELECT u.id AS "userId",p.id AS "partyId" FROM public.users u
 JOIN public.parties p ON p.user_id=u.id
 WHERE u.oidc_issuer=$1 AND u.oidc_subject=$2 AND u.account_type='customer'
 AND u.status='active' AND p.status='active' LIMIT 2`,[i.issuer,i.subject]);
 if(r.rowCount===0&&r.rows.length===0)throw new ApiError(403,'account_not_active');
 if(r.rowCount!==1||r.rows.length!==1)throw new ApiError(503,'authentication_unavailable');
 const row=r.rows[0];
 if(!row||typeof row!=='object'||Array.isArray(row))throw new ApiError(503,'authentication_unavailable');
 const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
 if(typeof row.userId!=='string'||!uuid.test(row.userId)||typeof row.partyId!=='string'||!uuid.test(row.partyId))throw new ApiError(503,'authentication_unavailable');
 return {userId:row.userId,partyId:row.partyId};
}
