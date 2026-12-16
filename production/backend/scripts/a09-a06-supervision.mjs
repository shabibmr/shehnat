/** Connect the A06 observation adapter to A09 authenticated supervision.
 * Explicit caller-driven sampling only. No worker startup or network transport.
 */
import {createA06TelemetryConsumer} from './a09-a06-telemetry.mjs';
import {createAsyncMonitoringSampler} from './a09-async-monitoring.mjs';
import {createAuthenticatedMonitoringSupervisor} from './a09-monitoring-supervision.mjs';
const check=(v,c)=>{if(!v)throw Error(c)};
export function createA06AuthenticatedSupervision({consumerConfig,supervisorConfig,timeoutMs,clock=Date.now,monotonic}){
 const c=supervisorConfig?.collectorConfig;
 check(c&&consumerConfig&&c.collectorId===consumerConfig.collectorId&&c.workerInstanceId===consumerConfig.workerInstanceId,'A06_SUPERVISION_IDENTITY');
 check(Number.isSafeInteger(timeoutMs)&&timeoutMs>0&&timeoutMs<=60000&&consumerConfig.maxCollectionMs<=c.maxCollectionMs&&consumerConfig.maxCollectionMs<=timeoutMs,'A06_SUPERVISION_BUDGET');
 const consumer=createA06TelemetryConsumer({...consumerConfig,clock,...(monotonic?{monotonic}:{})});
 const supervisor=createAuthenticatedMonitoringSupervisor(supervisorConfig);
 const sampler=createAsyncMonitoringSampler({readObservation:consumer.readObservation,supervisor,timeoutMs,clock,...(monotonic?{monotonic}:{})});
 let closed=false;
 return Object.freeze({
  observeQueue(value){check(!closed,'A06_SUPERVISION_CLOSED');return consumer.observeQueue(value)},
  sample(){check(!closed,'A06_SUPERVISION_CLOSED');return sampler.sample()},
  isBusy(){return sampler.isBusy()},
  close(){if(!closed){closed=true;sampler.close();consumer.close()}}
 });
}
