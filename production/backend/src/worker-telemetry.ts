// Compatible with BE-23 processOutboxBatch and runRegistrationOutboxLoop contracts.
type BatchResult={published:number;failed:number;lost:number};
const outcomes=['idle','published','failed','lease_lost','worker_error'] as const;
type Outcome=typeof outcomes[number];
export function createWorkerTelemetry(){
 const registration:Record<Outcome,number>={idle:0,published:0,failed:0,lease_lost:0,worker_error:0};
 const localStages=['registration_delivered','registration_idle','registration_published','registration_failed','registration_lease_lost','local_idle','local_published','local_failed','local_lease_lost','financial_idle','financial_published','financial_failed','financial_lease_lost','domain_idle','domain_published','domain_failed','domain_lease_lost','worker_error'] as const;
 const local:Record<string,number>=Object.fromEntries(localStages.map(key=>[key,0]));
 const batches={attempts:0,completed:0,errors:0,inFlight:0,published:0,failed:0,lost:0,totalDurationMs:0,maxDurationMs:0};
 let unknownReports=0;
 const add=(a:number,b:number)=>Math.min(Number.MAX_SAFE_INTEGER,a+b);
 function reportRegistration(status:string){
  if(!outcomes.includes(status as Outcome)){unknownReports=add(unknownReports,1);return}
  const key=status as Outcome;registration[key]=add(registration[key],1);
 }
 function reportLocal(status:string){if(!Object.hasOwn(local,status)){unknownReports=add(unknownReports,1);return}local[status]=add(local[status],1)}
 async function observeBatch<T extends BatchResult>(work:()=>Promise<T>):Promise<T>{
  const start=performance.now();batches.attempts=add(batches.attempts,1);batches.inFlight++;
  try{
   const r=await work();
   if(!r||![r.published,r.failed,r.lost].every(n=>Number.isInteger(n)&&n>=0&&n<=20)||r.published+r.failed+r.lost>20)throw Error('invalid outbox batch result');
   batches.completed=add(batches.completed,1);
   for(const key of ['published','failed','lost'] as const)batches[key]=add(batches[key],r[key]);
   return r;
  }catch(e){batches.errors=add(batches.errors,1);throw e}
  finally{batches.inFlight--;const elapsed=Math.max(0,Math.round(performance.now()-start));batches.totalDurationMs=add(batches.totalDurationMs,elapsed);batches.maxDurationMs=Math.max(batches.maxDurationMs,elapsed)}
 }
 return {reportRegistration,reportLocal,observeBatch,snapshot:()=>({registration:{...registration},local:{...local},unknownReports,batches:{...batches}})};
}
