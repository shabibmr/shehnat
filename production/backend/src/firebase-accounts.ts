import {ApiError} from './auth.js';
import {googleAccess,type ServiceAccount} from './fcm.js';

export interface StaffLogins {
 create(uid:string,username:string,password:string):Promise<void>;
 setPassword(uid:string,password:string):Promise<void>;
 remove(uid:string):Promise<void>;
}
const unavailable=()=>new ApiError(503,'staff_login_unavailable');

/** Staff logins in Firebase Authentication. Never log a request here: it carries a password. */
export function firebaseAccounts(account:ServiceAccount,request:typeof fetch=fetch):StaffLogins{
 const access=googleAccess(account,'https://www.googleapis.com/auth/identitytoolkit',request);
 async function call(path:string,body:Record<string,unknown>){
  const signal=AbortSignal.timeout(10000);
  let response:Response,text:string;
  try{
   response=await request(`https://identitytoolkit.googleapis.com/v1/projects/${account.project_id}/accounts${path}`,{
    method:'POST',headers:{authorization:`Bearer ${await access.token(signal)}`,'content-type':'application/json'},body:JSON.stringify(body),signal
   });
   text=await response.text();
  }catch{throw unavailable()}
  if(response.ok)return;
  if(response.status===401)access.forget();
  if(text.includes('EMAIL_EXISTS'))throw new ApiError(409,'username_taken');
  if(text.includes('WEAK_PASSWORD')||text.includes('PASSWORD_DOES_NOT_MEET_REQUIREMENTS'))throw new ApiError(422,'weak_password');
  throw unavailable();
 }
 return {
  // Matches the address in migration 243. It is marked verified because authenticator enrolment needs that.
  create:(uid,username,password)=>call('',{localId:uid,email:username+'@staff.shehnat.invalid',emailVerified:true,password}),
  // validSince ends the sessions opened with the old password.
  setPassword:(uid,password)=>call(':update',{localId:uid,password,validSince:String(Math.floor(Date.now()/1000))}),
  remove:uid=>call(':delete',{localId:uid})
 };
}
