/** Local alert transition ledger and authenticated receipt evidence.
 * No delivery transport or production alert activation. */
import {createHash,randomUUID} from 'node:crypto';
import {createEvidenceTrustPolicy} from './a09-trust-lifecycle.mjs';
const check=(ok,code)=>{if(!ok)throw Error(code)};
const ms=v=>Number.isSafeInteger(v)&&v>=0;
const states=new Set(['healthy','degraded','unknown']);
const families=new Set(['registration','local','financial','domain','unhandled','queue','worker']);
const reasons=new Set(['queue_missing','queue_invalid','queue_stale','queue_future','worker_missing','worker_invalid','worker_starting','worker_stale','worker_degraded','backlog','oldestBacklogAgeMs','exhausted','dead']);
const digest=v=>createHash('sha256').update(JSON.stringify(v)).digest('hex');
export function createAlertEvidenceLedger({trustEntries,destinationId,receiptTimeoutMs,maxPending=100}){
 check(typeof destinationId==='string'&&/^[a-f0-9]{32}$/.test(destinationId)&&ms(receiptTimeoutMs)&&receiptTimeoutMs>0&&receiptTimeoutMs<=86400000&&Number.isSafeInteger(maxPending)&&maxPending>0&&maxPending<=1000,'ALERT_POLICY');
 const trust=createEvidenceTrustPolicy(trustEntries),pending=new Map();
 let lastState=null,lastClock=0;
 function clock(now){check(ms(now)&&now>=lastClock,'ALERT_CLOCK');lastClock=now}
 function expire(now){
  for(const [id,p] of pending)if(now-p.createdAtMs>=receiptTimeoutMs)pending.delete(id);
 }
 return {transition(evidence,now){
  clock(now);expire(now);
  check(evidence&&states.has(evidence.state)&&evidence.observedAtMs===now,'ALERT_OBSERVATION');
  const findings=(evidence.findings??[]);
  check(Array.isArray(findings)&&findings.length<=64&&findings.every(f=>f&&families.has(f.family)&&reasons.has(f.reason)),'ALERT_FINDINGS');
  const state=evidence.state;
  if(state===lastState)return null;
  if(lastState===null&&state==='healthy'){lastState=state;return null}
  check(pending.size<maxPending,'ALERT_CAPACITY');
  const alert={format:'shehnat-a09-alert-v1',alertId:randomUUID(),destinationId,previousState:lastState,state,createdAtMs:now,findings:findings.map(f=>({family:f.family,reason:f.reason}))};
  const alertSha256=digest(alert);
  pending.set(alert.alertId,{alertSha256,createdAtMs:now});
  lastState=state;
  return {...alert,alertSha256,deliveryVerified:false,productionReady:false};
 },acknowledge({record,envelope,keyFingerprint},now){
  clock(now);expire(now);
  const verified=trust.authenticate({kind:'alert-receipt',record,envelope,keyFingerprint,nowMs:now});
  const r=JSON.parse(Buffer.from(envelope.payload,'base64url').toString('utf8')).record;
  const p=pending.get(r.alertId);
  check(p&&r.format==='shehnat-a09-alert-receipt-v1'&&r.destinationId===destinationId&&r.alertSha256===p.alertSha256&&r.status==='accepted','ALERT_RECEIPT_BINDING');
  check(ms(r.receivedAtMs)&&r.receivedAtMs>=p.createdAtMs&&r.receivedAtMs<=now,'ALERT_RECEIPT_TIME');
  pending.delete(r.alertId);
  return {format:'shehnat-a09-alert-receipt-evidence-v1',receiptSignatureVerified:true,configuredKeyLifecycleVerified:verified.configuredKeyLifecycleVerified,reportedAcceptanceVerified:true,actualDeliveryVerified:false,productionReady:false};
 },pendingCount(now){clock(now);expire(now);return pending.size}};
}
