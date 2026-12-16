import { performance } from 'node:perf_hooks';
import { createHash } from 'node:crypto';

// Injected transport and optional local receipt archive; no production activation.
export function createAlertDeliveryAdapter({ledger, transport, receiptArchive=null, timeoutMs=5000, maxAttempts=3, monotonicNow=()=>performance.now(), wallNow=Date.now}) {
 if (!ledger || typeof ledger.acknowledge!=='function' || typeof transport!=='function' || !Number.isSafeInteger(timeoutMs) || timeoutMs<1 || timeoutMs>60000 || !Number.isSafeInteger(maxAttempts) || maxAttempts<1 || maxAttempts>5) throw Error('ALERT_DELIVERY_POLICY');
 if(receiptArchive!==null&&typeof receiptArchive.persist!=='function')throw Error('ALERT_ARCHIVE_POLICY');
 const active=new Set();
 const states=new Set(['healthy','degraded','unknown']);
 const families=new Set(['registration','local','financial','domain','unhandled','queue','worker']);
 const reasons=new Set(['queue_missing','queue_invalid','queue_stale','queue_future','worker_missing','worker_invalid','worker_starting','worker_stale','worker_degraded','backlog','oldestBacklogAgeMs','exhausted','dead']);
 const data=(o,k)=>Object.getOwnPropertyDescriptor(o,k)?.value;
 const safePayload=alert=>{
  if(!alert||typeof alert!=='object')return null;
  const payload=Object.fromEntries(['format','alertId','destinationId','previousState','state','createdAtMs','findings'].map(k=>[k,data(alert,k)]));
  const {format,alertId,destinationId,previousState,state,createdAtMs,findings}=payload;
  if(format!=='shehnat-a09-alert-v1'||typeof alertId!=='string'||! /^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$/.test(alertId)||typeof destinationId!=='string'||! /^[a-f0-9]{32}$/.test(destinationId)||!(previousState===null||states.has(previousState))||!states.has(state)||!Number.isSafeInteger(createdAtMs)||createdAtMs<0||!Array.isArray(findings)||findings.length>64)return null;
  const clean=[];
  for(let i=0;i<findings.length;i++){
   const f=data(findings,String(i));
   if(!f||typeof f!=='object'||Reflect.ownKeys(f).length!==2)return null;
   const family=data(f,'family'),reason=data(f,'reason');
   if(!families.has(family)||!reasons.has(reason))return null;
   clean.push({family,reason});
  }
  return {...payload,findings:clean};
 };
 const failure=(code,attempts)=>({code,attempts,actualDeliveryVerified:false,productionReady:false});
 return async function deliver(alert,{signal}={}) {
  let payload,key,wire;
  try {
   payload=safePayload(alert);key=alert&&data(alert,'alertSha256');
   if(!payload||typeof key!=='string'||! /^[a-f0-9]{64}$/.test(key)||createHash('sha256').update(JSON.stringify(payload)).digest('hex')!==key)return failure('invalid_alert',0);
   wire=JSON.stringify({...payload,alertSha256:key});
  } catch {return failure('invalid_alert',0);}
  const {alertId}=payload;
  if(active.has(alertId)||active.size>=100)return failure('delivery_busy',0);
  let initial;
  try {initial=monotonicNow();} catch {return failure('invalid_clock',0);}
  if(!Number.isFinite(initial)||initial<0||initial>Number.MAX_SAFE_INTEGER-timeoutMs)return failure('invalid_clock',0);
  active.add(alertId);
  const controller=new AbortController();
  let timer, attempts=0, last='transport_failed', inFlight=null;
  const deadline=initial+timeoutMs;
  let lastClock=initial;
  const cancel=()=>controller.abort();
  const stopped=()=>{
   if(signal?.aborted)return 'cancelled';
   let now;try{now=monotonicNow();}catch{return 'invalid_clock';}
   if(!Number.isFinite(now)||now<lastClock||now>Number.MAX_SAFE_INTEGER)return 'invalid_clock';
   lastClock=now;
   return controller.signal.aborted||now>=deadline?'deadline':null;
  };
  const abortPromise=new Promise(resolve=>controller.signal.addEventListener('abort',()=>resolve({aborted:true}),{once:true}));
  try {
   signal?.addEventListener('abort',cancel,{once:true});
   if(signal?.aborted) cancel();
   timer=setTimeout(cancel,timeoutMs);
   while(attempts<maxAttempts) {
    const stop=stopped(); if(stop) return failure(stop,attempts);
    attempts++;
    // Retain the slot until the transport settles even when it ignores abort.
    // The result handler never acknowledges a late receipt.
    const task=Promise.resolve().then(()=>{if(stopped())throw Error('stopped');return transport({alert:JSON.parse(wire),idempotencyKey:key,signal:controller.signal});}).then(receipt=>({receipt}),()=>({failed:true}));
    inFlight=task;
    task.then(()=>{if(inFlight===task)inFlight=null;});
    const outcome=await Promise.race([abortPromise,task]);
    const late=stopped(); if(late||outcome.aborted) return failure(late??'deadline',attempts);
    if(outcome.failed) continue;
    try {
     if(outcome.receipt?.record?.alertId!==alertId || outcome.receipt?.record?.alertSha256!==key) throw Error('binding');
     let wall;try{wall=wallNow();}catch{return failure('invalid_clock',attempts);}
     if(!Number.isSafeInteger(wall)||wall<0)return failure('invalid_clock',attempts);
     const finalStop=stopped();if(finalStop)return failure(finalStop,attempts);
     const evidence=ledger.acknowledge(outcome.receipt,wall);
     if(evidence?.receiptSignatureVerified!==true)throw Error('unverified acknowledgement');
     if(receiptArchive!==null){
      try{
       const archived=receiptArchive.persist(JSON.parse(wire),outcome.receipt,wall);
       if(archived?.receiptSignatureVerified!==true||archived?.configuredKeyLifecycleVerified!==true)throw Error('archive');
      }catch{return failure('receipt_persistence_failed',attempts);}
      const afterPersist=stopped();if(afterPersist)return failure(afterPersist,attempts);
     }
     return {...evidence,code:'receipt_verified',attempts,receiptPersisted:receiptArchive!==null,actualDeliveryVerified:false,productionReady:false};
    } catch {last='receipt_rejected';}
   }
   return failure(last,attempts);
  } finally {
   clearTimeout(timer); signal?.removeEventListener('abort',cancel); controller.abort();
   if(inFlight!==null)inFlight.then(()=>active.delete(alertId));
   else active.delete(alertId);
  }
 };
}
