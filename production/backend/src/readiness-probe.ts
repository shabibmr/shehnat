import {performance} from 'node:perf_hooks';
import type {Pool} from 'pg';
/** Coalesce concurrent readiness queries. No credentials, database identities or error strings exposed.
 * Existing pool connection and statement limits bound the underlying pg work; a response deadline
 * does not cancel SQL, so retain the in-flight promise until the query actually settles.
 */
export function createReadinessProbe(pool:Pick<Pool,'query'>,options={deadlineMs:2000,cacheMs:1000}){
 if(!Number.isInteger(options.deadlineMs)||options.deadlineMs<100||options.deadlineMs>10000||!Number.isInteger(options.cacheMs)||options.cacheMs<0||options.cacheMs>5000)throw Error('invalid readiness configuration');
 let inFlight:Promise<boolean>|undefined;
 let cached:{ok:boolean;at:number}|undefined;
 let stopped=false;
 const counts={checks:0,cacheHits:0,coalesced:0,queries:0,queryFailures:0,timeouts:0};
 const increment=(key:keyof typeof counts)=>{if(counts[key]<Number.MAX_SAFE_INTEGER)counts[key]++};
 function start(){
  if(inFlight){increment('coalesced');return inFlight}
  increment('queries');
  const query=Promise.resolve().then(()=>pool.query('SELECT 1 AS ok')).then(r=>Array.isArray(r?.rows)&&r.rows.length===1&&r.rows[0]?.ok===1).catch(()=>false);
  inFlight=query.then(ok=>{if(!ok)increment('queryFailures');if(!stopped)cached={ok,at:performance.now()};return ok}).finally(()=>{inFlight=undefined});
  return inFlight;
 }
 async function check(){
  if(stopped)return false;
  increment('checks');
  if(!inFlight&&cached&&performance.now()-cached.at<options.cacheMs){increment('cacheHits');return cached.ok}
  let timer:ReturnType<typeof setTimeout>|undefined;
  try{
   const result=await Promise.race([start(),new Promise<boolean>(resolve=>{timer=setTimeout(()=>{increment('timeouts');resolve(false)},options.deadlineMs);timer.unref()})]);
   return !stopped&&result;
  }finally{if(timer!==undefined)clearTimeout(timer)}
 }
 function stop(){stopped=true;cached=undefined}
 return {check,stop,snapshot:()=>({...counts,inFlight:inFlight!==undefined,stopped})};
}
