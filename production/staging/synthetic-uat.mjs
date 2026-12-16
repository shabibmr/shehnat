import {pathToFileURL} from 'node:url';
import {PROJECT,ORIGIN} from './staging-preflight.mjs';
const fail=()=>{throw Error('Invalid synthetic staging token or identity')};
// The claims are only a local safety filter, NOT authentication. The server
// cryptographically verifies the token before any registration is attempted.
function parseSyntheticToken(token,factor,mode='fresh'){
 const now=Date.now()/1000;
 let p;try{if(typeof token!=='string'||token.length>8192||token.split('.').length!==3)fail();p=JSON.parse(Buffer.from(token.split('.')[1],'base64url').toString())}catch{fail()}
 if(p.iss!=='https://securetoken.google.com/'+PROJECT||p.aud!==PROJECT||p.email_verified!==true||typeof p.sub!=='string'||!p.sub||p.sub.length>255||typeof p.email!=='string'||!/^shehnat[.]uat[.][a-z0-9]+@gmail[.]com$/i.test(p.email)||!Number.isFinite(p.iat)||!Number.isFinite(p.exp)||p.iat>now+30||p.exp<=p.iat)fail();
 if(mode==='fresh'?(now-p.iat>600||p.exp<=now):mode==='stale'?(now-p.iat<=900||p.exp<=now):mode==='expired'?(p.exp>now):true)fail();
 if(factor==='totp'&&p.firebase?.sign_in_second_factor!=='totp')fail();
 if(factor==='none'&&p.firebase?.sign_in_second_factor!==undefined)fail();
 return {subject:p.sub,email:p.email.toLowerCase(),iat:p.iat,exp:p.exp};
}
export function syntheticIdentity(token,factor){const {subject,email}=parseSyntheticToken(token,factor);return {subject,email}}
async function call(fetcher,token,path,body){
 const response=await fetcher(ORIGIN+path,{method:body?'POST':'GET',headers:{Authorization:'Bearer '+token,...(body?{'Content-Type':'application/json'}:{})},...(body?{body:JSON.stringify(body)}:{}),redirect:'error',cache:'no-store',signal:AbortSignal.timeout(15000)});
 let data;try{data=await response.json()}catch{throw Error('Invalid staging API response')}
 return {status:response.status,data};
}
function check(condition,label){if(!condition)throw Error('Staging check failed: '+label)}
export async function verifyMfa({singleFactor,totp,customer},fetcher=fetch){
 const a=syntheticIdentity(singleFactor,'none'),b=syntheticIdentity(totp,'totp'),c=syntheticIdentity(customer);
 check(new Set([a.subject,b.subject,c.subject]).size===3&&new Set([a.email,b.email,c.email]).size===3,'distinct synthetic staff and customer identities');
 const denied=await call(fetcher,singleFactor,'/api/v1/me');
 check(denied.status===403&&denied.data.code==='staff_mfa_required','Google-only staff denied');
 const allowed=await call(fetcher,totp,'/api/v1/me');
 check(allowed.status===200&&allowed.data.accountType==='staff','TOTP staff allowed');
 const own=await call(fetcher,customer,'/api/v1/me');
 check(own.status===200&&own.data.accountType==='customer','customer unaffected');
 const staff=await call(fetcher,customer,'/api/v1/staff/approvals');
 check(staff.status===403&&staff.data.code==='staff_required','customer staff access denied');
 return 'MFA API acceptance passed (browser enrollment/recovery remains manual)';
}
// These must be genuine, separately captured tokens from the same synthetic
// staff identity. Local decoding is only a safety filter; the API verifies JWTs.
export async function verifySession({fresh,stale,expired},fetcher=fetch){
 const a=parseSyntheticToken(fresh,'totp'),b=parseSyntheticToken(stale,'totp','stale'),c=parseSyntheticToken(expired,'totp','expired');
 check(a.subject===b.subject&&a.subject===c.subject&&a.email===b.email&&a.email===c.email,'same synthetic staff identity');
 check(a.iat>b.iat&&a.iat>c.iat,'fresh token issued after previous tokens');
 const active=await call(fetcher,fresh,'/api/v1/me');
 check(active.status===200&&active.data.accountType==='staff','fresh staff token accepted');
 for(const [label,t] of [['stale',stale],['expired',expired]]){
  const result=await call(fetcher,t,'/api/v1/me');
  check(result.status===401&&result.data.code==='invalid_token',label+' token denied');
 }
 return 'Token age and expiry API acceptance passed (browser refresh and revocation evidence still required)';
}
export async function seedCustomer(token,{apply=false,fetcher=fetch}={}){
 const identity=syntheticIdentity(token);
 const label='SYNTHETIC UAT '+identity.email.split('@')[0].split('.').at(-1);
 const eligibility=await call(fetcher,token,'/api/v1/auth/registration-eligibility');
 check(eligibility.status===200&&typeof eligibility.data.eligible==='boolean','verified registration eligibility');
 if(eligibility.data.eligible){
  if(!apply)return 'Dry run: synthetic customer eligible; no writes';
  const created=await call(fetcher,token,'/api/v1/auth/register',{firstName:'Synthetic',displayName:label});
  check(created.status===201,'customer registration');
 }
 const me=await call(fetcher,token,'/api/v1/me');
 check(me.status===200&&me.data.accountType==='customer'&&me.data.partyId,'customer identity');
 const party=await call(fetcher,token,'/api/v1/me/party');
 check(party.status===200&&party.data.display_name===label&&party.data.id===me.data.partyId,'existing synthetic fixture identity');
 return 'Synthetic customer verified; no financial operations invoked';
}
if(process.argv[1]&&import.meta.url===pathToFileURL(process.argv[1]).href){
 const args=process.argv.slice(2);
 try{
  if(args.length===1&&args[0]==='mfa')console.log(await verifyMfa({singleFactor:process.env.UAT_SINGLE_FACTOR_TOKEN,totp:process.env.UAT_TOTP_TOKEN,customer:process.env.UAT_CUSTOMER_TOKEN}));
  else if(args.length===1&&args[0]==='session')console.log(await verifySession({fresh:process.env.UAT_FRESH_TOKEN,stale:process.env.UAT_STALE_TOKEN,expired:process.env.UAT_EXPIRED_TOKEN}));
  else if(args[0]==='seed'&&(args.length===1||(args.length===2&&args[1]==='--apply')))console.log(await seedCustomer(process.env.UAT_CUSTOMER_TOKEN,{apply:args[1]==='--apply'}));
  else throw Error('Usage: synthetic-uat.mjs mfa | session | seed [--apply]');
 }catch(e){console.error(e.message.startsWith('Staging check failed:')||e.message.startsWith('Usage:')?e.message:'Staging UAT failed; inspect configuration and token freshness without logging secrets');process.exitCode=1}
}
