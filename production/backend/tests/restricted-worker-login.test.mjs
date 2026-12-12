import test from 'node:test';import assert from 'node:assert/strict';import {Pool} from 'pg';
import {runLocalWorker} from '../dist/local-worker-service.js';
import {assertWorkerRuntime} from '../dist/worker-runtime.js';import {readOutboxQueueHealth,renderQueueMetrics} from '../dist/outbox-queue-health.js';
const url=process.env.RESTRICTED_WORKER_DATABASE_URL,adminUrl=process.env.DATABASE_URL;
test('real worker login sees only fixed aggregates and denies mixed capabilities',{skip:!url||!adminUrl},async()=>{
 const pool=new Pool({connectionString:url}),admin=new Pool({connectionString:adminUrl});
 try{
  const client=await pool.connect();try{
   await assertWorkerRuntime(client);
   const sample=await readOutboxQueueHealth(client);assert.equal(sample.families.length,5);assert.match(renderQueueMetrics(sample),/shehnat_outbox_backlog/);
   for(const sql of ["SELECT * FROM public.outbox_events LIMIT 1","SELECT public.outbox_claim(1,60)","SELECT public.process_next_treasury_export()"]){await assert.rejects(client.query(sql),e=>e.code==='42501')}
  }finally{client.release()}
  await admin.query('GRANT shehnat_report_processor TO shehnat_ci_worker');
  try{await assert.rejects(assertWorkerRuntime(pool),/unsafe worker identity/)}finally{await admin.query('REVOKE shehnat_report_processor FROM shehnat_ci_worker')}
  await assertWorkerRuntime(pool);
  const abort=new AbortController(),statuses=[],samples=[];
  await runLocalWorker(pool,abort.signal,status=>statuses.push(status),sample=>{samples.push(sample);abort.abort()},1);
  assert.deepEqual(statuses,['queue_sampled']);
  assert.equal(samples.length,1);assert.equal(samples[0].families.length,5);
  assert.equal(pool.totalCount,pool.idleCount,'supervised shutdown must release the real worker connection');
 }finally{await pool.end();await admin.end()}
});
