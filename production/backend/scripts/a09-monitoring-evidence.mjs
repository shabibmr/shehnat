/** Bounded read-only collector evidence. Not a worker supervisor or exporter. */
import {createOperationalHealthEvaluator} from '../dist/a09-operational-health.js';
const id=v=>typeof v==='string'&&/^[a-f0-9]{32}$/.test(v);
const ms=v=>Number.isSafeInteger(v)&&v>=0;
const check=(v,code)=>{if(!v)throw Error(code)};
export function createMonitoringEvidenceCollector({thresholds,collectorId,workerInstanceId,maxCollectionMs,maxObservationAgeMs}){
 check(id(collectorId)&&id(workerInstanceId),'COLLECTOR_IDENTITY');
 check(ms(maxCollectionMs)&&maxCollectionMs>0&&maxCollectionMs<=60000&&ms(maxObservationAgeMs)&&maxObservationAgeMs>0&&maxObservationAgeMs<=86400000,'COLLECTOR_POLICY');
 const evaluator=createOperationalHealthEvaluator(thresholds);
 let lastSequence=0,lastTime=-1,lastQueueTime=-1,lastWorkerTime=-1;
 return {collect(observation,nowMs){
  check(ms(nowMs)&&nowMs>=lastTime,'COLLECTOR_CLOCK');
  check(observation&&observation.collectorId===collectorId&&observation.workerInstanceId===workerInstanceId,'OBSERVATION_IDENTITY');
  check(Number.isSafeInteger(observation.sequence)&&observation.sequence>lastSequence,'OBSERVATION_SEQUENCE');
  const {startedAtMs,finishedAtMs,workerObservedAtMs}=observation;
  check(ms(startedAtMs)&&ms(finishedAtMs)&&startedAtMs<=finishedAtMs&&finishedAtMs<=nowMs&&finishedAtMs-startedAtMs<=maxCollectionMs&&nowMs-startedAtMs<=maxObservationAgeMs,'OBSERVATION_WINDOW');
  const queueAt=typeof observation.queue?.sampledAt==='string'?Date.parse(observation.queue.sampledAt):NaN;
  // Both sources must be freshly observed within this collection window.
  // Repeated or regressing observations cannot claim a healthy transition.
  const queueFresh=ms(queueAt)&&queueAt>=startedAtMs&&queueAt<=finishedAtMs&&queueAt>lastQueueTime;
  const workerFresh=ms(workerObservedAtMs)&&workerObservedAtMs>=startedAtMs&&workerObservedAtMs<=finishedAtMs&&workerObservedAtMs>lastWorkerTime;
  const result=evaluator.evaluate({queue:queueFresh?observation.queue:null,worker:workerFresh?observation.worker:null,workerObservedAtMs:workerFresh?workerObservedAtMs:null,nowMs});
  lastSequence=observation.sequence;lastTime=nowMs;
  if(queueFresh)lastQueueTime=queueAt;
  if(workerFresh)lastWorkerTime=workerObservedAtMs;
  return {...result,format:'shehnat-a09-monitoring-evidence-v1',sequence:lastSequence,collectionDurationMs:finishedAtMs-startedAtMs,queueObservationFresh:queueFresh,workerObservationFresh:workerFresh,collectorIdentityMatched:true,supervisionVerified:false,authenticatedCollectorVerified:false,alertDeliveryVerified:false};
 }};
}
