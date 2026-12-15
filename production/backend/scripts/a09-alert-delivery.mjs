import { performance } from 'node:perf_hooks';
import { createHash } from 'node:crypto';

// Injected transport only. No provider configuration, persistence or production activation.
export function createAlertDeliveryAdapter({ledger, transport, timeoutMs=5000, maxAttempts=3, monotonicNow=()=>performance.now(), wallNow=Date.now}) {
 if (!ledger || typeof ledger.acknowledge!=='function' || typeof transport!=='function' || !Number.isSafeInteger(timeoutMs) || timeoutMs<1 || timeoutMs>60000 || !Number.isSafeInteger(maxAttempts) || maxAttempts<1 || maxAttempts>5) throw Error('ALERT_DELIVERY_POLICY');
 const active=new Set();
 const failure=(code,attempts)=>({code,attempts,actualDeliveryVerified:false,productionReady:false});
 return async function deliver(alert,{signal}={}) {
  if (!alert || !/^[a-f0-9-]{36}$/.test(alert.alertId) || !/^[a-f0-9]{64}$/.test(alert.alertSha256) || !/^[a-f0-9]{32}$/.test(alert.destinationId)) return failure('invalid_alert',0);
  const {format,alertId,destinationId,previousState,state,createdAtMs,findings}=alert;
  const payload={format,alertId,destinationId,previousState,state,createdAtMs,findings};
  if(createHash('sha256').update(JSON.stringify(payload)).digest('hex')!==alert.alertSha256) return failure('invalid_alert',0);
  const wire=JSON.stringify({...payload,alertSha256:alert.alertSha256});
  const key=alert.alertSha256;
  if(active.has(key)||active.size>=100) return failure('delivery_busy',0);
  active.add(key);
  const controller=new AbortController();
  let timer, attempts=0, last='transport_failed';
  const deadline=monotonicNow()+timeoutMs;
  const cancel=()=>controller.abort();
  const stopped=()=>signal?.aborted?'cancelled':controller.signal.aborted||monotonicNow()>=deadline?'deadline':null;
  const abortPromise=new Promise(resolve=>controller.signal.addEventListener('abort',()=>resolve({aborted:true}),{once:true}));
  try {
   signal?.addEventListener('abort',cancel,{once:true});
   if(signal?.aborted) cancel();
   timer=setTimeout(cancel,timeoutMs);
   while(attempts<maxAttempts) {
    const stop=stopped(); if(stop) return failure(stop,attempts);
    attempts++;
    const outcome=await Promise.race([abortPromise,Promise.resolve().then(()=>transport({alert:JSON.parse(wire),idempotencyKey:key,signal:controller.signal})).then(receipt=>({receipt}),()=>({failed:true}))]);
    const late=stopped(); if(late||outcome.aborted) return failure(late??'deadline',attempts);
    if(outcome.failed) continue;
    try {
     if(outcome.receipt?.record?.alertId!==alertId || outcome.receipt?.record?.alertSha256!==key) throw Error('binding');
     const evidence=ledger.acknowledge(outcome.receipt,wallNow());
     return {...evidence,code:'receipt_verified',attempts,actualDeliveryVerified:false,productionReady:false};
    } catch {last='receipt_rejected';}
   }
   return failure(last,attempts);
  } finally {
   clearTimeout(timer); signal?.removeEventListener('abort',cancel); controller.abort(); active.delete(key);
  }
 };
}
