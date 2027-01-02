import {importPKCS8,SignJWT} from 'jose';

export type PushMessage={token:string;title:string;body:string;notice:string;notificationId:string;recordId:string|null;group:string};
export type PushOutcome='sent'|'retry'|'invalid_token'|'rejected';
export type ServiceAccount={project_id:string;client_email:string;private_key:string};

export function parseServiceAccount(text:string):ServiceAccount{
 const value=JSON.parse(text) as Partial<ServiceAccount>;
 if(!value||!/^[a-z][a-z0-9-]{4,28}[a-z0-9]$/.test(value.project_id??'')||!value.client_email?.endsWith('.gserviceaccount.com')||!value.private_key?.includes('PRIVATE KEY'))throw Error('invalid FCM service account');
 return value as ServiceAccount;
}

/** Android channel ids are the group names; the app creates the same channels. */
export function fcmMessage(message:PushMessage){
 const {token,title,body,notice,notificationId,recordId,group}=message;
 return {message:{
  token,
  notification:{title,body},
  data:{notice,notificationId,...(recordId?{recordId}:{})},
  // One notice is one entry, even if it is delivered twice.
  android:{priority:'HIGH',notification:{tag:notificationId,channel_id:group}},
  apns:{headers:{'apns-collapse-id':notificationId},payload:{aps:{sound:'default'}}}
 }};
}

/** Google access token for a service account, reused until shortly before it expires. */
export function googleAccess(account:ServiceAccount,scope:string,request:typeof fetch=fetch){
 let cached:{value:string;expires:number}|undefined;
 const tokenUrl='https://oauth2.googleapis.com/token';
 async function token(signal?:AbortSignal){
  if(cached&&cached.expires>Date.now())return cached.value;
  const key=await importPKCS8(account.private_key,'RS256');
  const assertion=await new SignJWT({scope}).setProtectedHeader({alg:'RS256'}).setIssuer(account.client_email).setAudience(tokenUrl).setIssuedAt().setExpirationTime('1h').sign(key);
  const response=await request(tokenUrl,{method:'POST',body:new URLSearchParams({grant_type:'urn:ietf:params:oauth:grant-type:jwt-bearer',assertion}),signal});
  const json=await response.json() as {access_token?:string;expires_in?:number};
  if(!response.ok||!json.access_token)throw Error('Google authorization failed');
  cached={value:json.access_token,expires:Date.now()+((json.expires_in??3600)-60)*1000};
  return cached.value;
 }
 return {token,forget:()=>{cached=undefined}};
}

/** FCM HTTP v1 with a service account; no Firebase Admin SDK. */
export function fcmSender(account:ServiceAccount,request:typeof fetch=fetch){
 const access=googleAccess(account,'https://www.googleapis.com/auth/firebase.messaging',request);
 return async function send(message:PushMessage,signal?:AbortSignal):Promise<PushOutcome>{
  const response=await request(`https://fcm.googleapis.com/v1/projects/${account.project_id}/messages:send`,{
   method:'POST',headers:{authorization:`Bearer ${await access.token(signal)}`,'content-type':'application/json'},
   body:JSON.stringify(fcmMessage(message)),signal
  });
  if(response.ok)return 'sent';
  if(response.status===401)access.forget();
  const error=await response.text().catch(()=>'');
  if(response.status===404||error.includes('UNREGISTERED'))return 'invalid_token';
  return response.status===401||response.status===429||response.status>=500?'retry':'rejected';
 };
}
