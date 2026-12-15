/** Offline authenticated observation lifecycle; no actual worker or exporter activation. */
import {createConfiguredEvidenceAuthenticator} from './a09-authenticated-evidence.mjs';
import {createMonitoringEvidenceCollector} from './a09-monitoring-evidence.mjs';
const check=(ok,code)=>{if(!ok)throw Error(code)};
const ms=v=>Number.isSafeInteger(v)&&v>=0;
export function createAuthenticatedMonitoringSupervisor(config){
 const {collectorConfig,maxSilenceMs,startedAtMs}=config;
 check(ms(startedAtMs)&&ms(maxSilenceMs)&&maxSilenceMs>0&&maxSilenceMs<=86400000,'SUPERVISION_POLICY');
 const collector=createMonitoringEvidenceCollector(collectorConfig);
 const authenticate=createConfiguredEvidenceAuthenticator(config);
 let lastClock=startedAtMs,lastReceipt=startedAtMs,state='unknown',received=false;
 function evidence(next,reason,now,extra={}){
  const transition=next===state?'unchanged':next==='healthy'?'recovered':next;
  state=next;lastClock=now;
  return {format:'shehnat-a09-supervision-evidence-v1',state,transition,reason,observedAtMs:now,...extra,actualWorkerSupervisionVerified:false,alertDeliveryVerified:false,productionReady:false};
 }
 function clock(now){check(ms(now)&&now>=lastClock,'SUPERVISION_CLOCK')}
 return {observe(record,envelope,now,keyFingerprint){
  clock(now);
  const signedEnvelope={payload:envelope?.payload,signature:envelope?.signature};
  const signer=authenticate({kind:'monitoring-observation',record,envelope:signedEnvelope,keyFingerprint,nowMs:now});
  const snapshot=JSON.parse(Buffer.from(signedEnvelope.payload,'base64url').toString('utf8')).record;
  const sample=collector.collect(snapshot,now);
  // An incomplete or repeated source observation never resets the silence deadline.
  if(sample.queueObservationFresh&&sample.workerObservationFresh&&sample.state!=='unknown'){
   lastReceipt=now;received=true;
  }
  return evidence(sample.state,'observation',now,{authenticatedCollectorVerified:true,configuredKeyLifecycleVerified:signer.configuredKeyLifecycleVerified===true,findings:sample.findings});
 },poll(now){
  clock(now);
  const timedOut=now-lastReceipt>=maxSilenceMs;
  if(timedOut)return evidence('unknown','observation_timeout',now,{authenticatedCollectorVerified:false});
  return evidence(state,received?'awaiting_observation':'starting',now,{authenticatedCollectorVerified:false});
 }};
}
