/** Bounded asynchronous adapter for read-only observation producers.
 * No worker startup, restart, exporter, network or provider activation.
 */
import {performance} from 'node:perf_hooks';
const check=(ok,code)=>{if(!ok)throw Error(code)};
export function createAsyncMonitoringSampler({readObservation,supervisor,timeoutMs,clock=Date.now,monotonic=()=>performance.now()}){
 check(typeof readObservation==='function'&&typeof supervisor?.observe==='function'&&typeof supervisor?.poll==='function','SAMPLER_CONTRACT');
 check(Number.isSafeInteger(timeoutMs)&&timeoutMs>0&&timeoutMs<=60000,'SAMPLER_TIMEOUT');
 let active=null,closed=false;
 function sample(){
  check(!closed,'SAMPLER_CLOSED');
  if(active)return active.result;
  const started=monotonic(),abort=new AbortController();
  let timer,finish,settled=false;
  const result=new Promise(resolve=>{finish=resolve});
  const task={result,abort,stop:()=>settle('stopped')};
  active=task;
  function settle(reason,value){
   if(settled)return;
   settled=true;clearTimeout(timer);
   if(reason!=='observed')abort.abort();
   let evidence;
   let now=null;
   try{
    now=clock();
    check(Number.isSafeInteger(now)&&now>=0,'SAMPLER_CLOCK');
    if(reason==='observed'){
     evidence=supervisor.observe(value.record,value.envelope,now,value.keyFingerprint);
    }else{
     supervisor.poll(now);
     evidence={state:'unknown',observedAtMs:now,authenticatedCollectorVerified:false};
    }
   }catch{
    reason='invalid_observation';
    evidence={state:'unknown',observedAtMs:now,authenticatedCollectorVerified:false};
   }
   finish({format:'shehnat-a09-async-monitoring-v1',outcome:reason,evidence,actualWorkerSupervisionVerified:false,alertDeliveryVerified:false,productionReady:false});
  }
  timer=setTimeout(()=>settle('timeout'),timeoutMs);
  // Keep the slot occupied until the actual producer finishes, even if it ignores
  // cancellation. This bounds concurrent work and prevents late acceptance.
  Promise.resolve().then(()=>readObservation({signal:abort.signal})).then(value=>{
   try{const elapsed=monotonic()-started;if(!Number.isFinite(elapsed)||elapsed<0)settle('invalid_observation');else if(elapsed>=timeoutMs)settle('timeout');else settle('observed',value)}catch{settle('invalid_observation')}
  },()=>settle('producer_failed')).finally(()=>{if(active===task)active=null});
  return result;
 }
 return {sample,close(){closed=true;active?.stop()},isBusy(){return active!==null}};
}
