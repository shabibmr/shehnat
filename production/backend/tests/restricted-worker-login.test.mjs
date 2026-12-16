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

test('restricted worker lease contention and crash recovery preserve event identity',{skip:!url||!adminUrl},async()=>{
 const pool=new Pool({connectionString:url}),admin=new Pool({connectionString:adminUrl});
 let id;
 try{
  const seeded=await admin.query("INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,available_at) VALUES('kyc.approved','application',uuidv7(),uuidv7()::text,'1800-01-01') RETURNING id");
  id=seeded.rows[0].id;
  const first=await pool.connect(),second=await pool.connect();
  try{
   await assertWorkerRuntime(first);await assertWorkerRuntime(second);
   await first.query('BEGIN');
   const a=(await first.query('SELECT * FROM public.outbox_claim_registration(60)')).rows.find(x=>x.id===id);
   assert.ok(a,'fixture must be claimed');
   const b=await second.query('BEGIN');
   try{assert.ok(!(await second.query('SELECT * FROM public.outbox_claim_registration(60)')).rows.some(x=>x.id===id),'locked event must not be reclaimed')}finally{await second.query('ROLLBACK')}
   await first.query('COMMIT');
   await admin.query("UPDATE public.outbox_events SET lease_until=clock_timestamp()-interval '1 second' WHERE id=$1",[id]);
   const recovered=(await second.query('SELECT * FROM public.outbox_claim_registration(60)')).rows.find(x=>x.id===id);
   assert.ok(recovered);assert.notEqual(recovered.lease_token,a.lease_token);
   assert.equal((await first.query("SELECT public.outbox_finish($1,$2,true,NULL) ok",[id,a.lease_token])).rows[0].ok,false);
   assert.equal((await second.query("SELECT public.outbox_finish($1,$2,false,'handler_failed') ok",[id,recovered.lease_token])).rows[0].ok,true);
   const state=(await admin.query('SELECT status,attempt_count,lease_token,published_at FROM public.outbox_events WHERE id=$1',[id])).rows[0];
   assert.deepEqual(state,{status:'failed',attempt_count:2,lease_token:null,published_at:null});
  }finally{await first.query('ROLLBACK');first.release();second.release()}
 }finally{if(id)await admin.query('DELETE FROM public.outbox_events WHERE id=$1',[id]);await pool.end();await admin.end()}
});
