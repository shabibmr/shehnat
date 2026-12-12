// Compatible with BE-23 processOutboxBatch and runRegistrationOutboxLoop contracts.
type BatchResult={published:number;failed:number;lost:number};
const outcomes=['idle','published','failed','lease_lost','worker_error'] as const;
type Outcome=typeof outcomes[number];
export function createWorkerTelemetry(now:()=>number=()=>performance.now()){
 const startedAt=now();let lastProgress:number|null=null,lastError:number|null=null,consecutiveErrors=0;
 const mark=(error:boolean)=>{const time=now();if(error){lastError=time;consecutiveErrors=Math.min(Number.MAX_SAFE_INTEGER,consecutiveErrors+1)}else{lastProgress=time;consecutiveErrors=0}};
 const families=['registration','local','financial','domain','queue','batch'] as const;
 type Family=typeof families[number];
 const familyState=Object.fromEntries(families.map(f=>[f,{lastActivity:null as number|null,lastError:null as number|null,consecutiveErrors:0}])) as Record<Family,{lastActivity:number|null;lastError:number|null;consecutiveErrors:number}>;
 function markFamily(f:Family,error:boolean){const s=familyState[f];s.lastActivity=now();if(error){s.lastError=s.lastActivity;s.consecutiveErrors=Math.min(Number.MAX_SAFE_INTEGER,s.consecutiveErrors+1)}else s.consecutiveErrors=0}
 const registration:Record<Outcome,number>={idle:0,published:0,failed:0,lease_lost:0,worker_error:0};
 const localStages=['registration_delivered','registration_idle','registration_published','registration_failed','registration_lease_lost','local_idle','local_published','local_failed','local_lease_lost','financial_idle','financial_published','financial_failed','financial_lease_lost','domain_idle','domain_published','domain_failed','domain_lease_lost','queue_sampled','queue_failed','worker_error'] as const;
 const local:Record<string,number>=Object.fromEntries(localStages.map(key=>[key,0]));
 const batches={attempts:0,completed:0,errors:0,inFlight:0,published:0,failed:0,lost:0,totalDurationMs:0,maxDurationMs:0};
 let unknownReports=0;
 const add=(a:number,b:number)=>Math.min(Number.MAX_SAFE_INTEGER,a+b);
 function reportRegistration(status:string){
  if(!outcomes.includes(status as Outcome)){unknownReports=add(unknownReports,1);return}
  const key=status as Outcome;registration[key]=add(registration[key],1);const error=key==='worker_error'||key==='failed'||key==='lease_lost';mark(error);markFamily('registration',error);
 }
 function reportLocal(status:string){if(!Object.hasOwn(local,status)){unknownReports=add(unknownReports,1);return}local[status]=add(local[status],1);const error=status==='worker_error'||status.endsWith('_failed')||status.endsWith('_lease_lost');mark(error);const family=status.split('_')[0] as Family;if(families.includes(family))markFamily(family,error)}
 async function observeBatch<T extends BatchResult>(work:()=>Promise<T>):Promise<T>{
  const start=now();batches.attempts=add(batches.attempts,1);batches.inFlight++;
  try{
   const r=await work();
   if(!r||![r.published,r.failed,r.lost].every(n=>Number.isInteger(n)&&n>=0&&n<=20)||r.published+r.failed+r.lost>20)throw Error('invalid outbox batch result');
   batches.completed=add(batches.completed,1);
   for(const key of ['published','failed','lost'] as const)batches[key]=add(batches[key],r[key]);
   mark(r.failed>0||r.lost>0);markFamily('batch',r.failed>0||r.lost>0);return r;
  }catch(e){batches.errors=add(batches.errors,1);mark(true);markFamily('batch',true);throw e}
  finally{batches.inFlight--;const elapsed=Math.max(0,Math.round(now()-start));batches.totalDurationMs=add(batches.totalDurationMs,elapsed);batches.maxDurationMs=Math.max(batches.maxDurationMs,elapsed)}
 }
 /** Process-local activity only; thresholds are caller policy, never proof of delivery or readiness. */
 function health(staleAfterMs:number){
  if(!Number.isSafeInteger(staleAfterMs)||staleAfterMs<1||staleAfterMs>86400000)throw Error('invalid worker health threshold');
  const time=now(),elapsed=(t:number)=>Math.max(0,Math.floor(time-t));
  const age=lastProgress===null?null:elapsed(lastProgress);
  const state=lastProgress===null&&elapsed(startedAt)<=staleAfterMs&&lastError===null?'starting':consecutiveErrors>0?'degraded':age===null||age>staleAfterMs?'stale':'active';
  return {state,lastProgressAgeMs:age,lastErrorAgeMs:lastError===null?null:elapsed(lastError),consecutiveErrors,inFlight:batches.inFlight,processLocal:true as const};
 }
 function familyHealth(staleAfterMs:number){health(staleAfterMs);const time=now();return Object.fromEntries(families.map(f=>{const s=familyState[f];const age=s.lastActivity===null?null:Math.max(0,Math.floor(time-s.lastActivity));return [f,{state:s.consecutiveErrors>0?'degraded':age===null?'unobserved':age>staleAfterMs?'stale':'active',lastActivityAgeMs:age,consecutiveErrors:s.consecutiveErrors}]}))}
 /** Required disposable service stages; unused batch path is not a readiness dependency.
  * A successful unrelated stage cannot mask a stale or degraded required family.
  * Not a production readiness endpoint or evidence of delivery success.
  */
 function localServiceHealth(staleAfterMs:number){
  const process=health(staleAfterMs),all=familyHealth(staleAfterMs);
  const required=['registration','local','financial','domain','queue'] as const;
  const states=Object.fromEntries(required.map(f=>[f,all[f].state]));
  const values=Object.values(states);
  const startupExpired=now()-startedAt>staleAfterMs;
  const state=process.state==='degraded'||values.includes('degraded')?'degraded':
   process.state==='stale'||values.includes('stale')||(startupExpired&&values.includes('unobserved'))?'stale':
   values.includes('unobserved')?'starting':'active';
  return {state,families:states,processLocal:true as const};
 }
 return {reportRegistration,reportLocal,observeBatch,health,familyHealth,localServiceHealth,snapshot:()=>({registration:{...registration},local:{...local},unknownReports,batches:{...batches}})};
}
