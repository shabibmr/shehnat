import {test} from 'node:test';import assert from 'node:assert/strict';
import {runDisposableExportSchedule} from '../dist/export-scheduler.js';
import {disposableExportEntry} from '../dist/export-entry.js';
const opts={intervalMs:1000,maxJobs:2,maxBatches:1};
test('one bounded schedule uses checked lease and emits aggregate-only result',async()=>{
 let calls=0,releases=[];const reports=[];
 const pool={async connect(){return {async query(){calls++;return {rows:[calls===1?{safe:true}:calls===2?{result:{id:'00000000-0000-7000-8000-000000000001',state:'ready'}}:{result:null}]}},release(v){releases.push(v)}}}};
 assert.deepEqual(await runDisposableExportSchedule(pool,new AbortController().signal,opts,x=>reports.push(x)),{completed:1,aborted:false});
 assert.deepEqual(reports,[{state:'processed',ready:1,failed:0}]);assert.equal(calls,3);assert.deepEqual(releases,[false]);
});
test('abort, invalid budgets and unsafe identity never claim or schedule more jobs',async()=>{
 const c=new AbortController();c.abort();
 assert.deepEqual(await runDisposableExportSchedule({async connect(){assert.fail()}},c.signal,opts,()=>assert.fail()),{completed:0,aborted:true});
 await assert.rejects(runDisposableExportSchedule({async connect(){assert.fail()}},new AbortController().signal,{...opts,maxBatches:121},()=>assert.fail()),/invalid/);
 await assert.rejects(runDisposableExportSchedule({async connect(){return {async query(){return {rows:[{safe:false}]}},release(v){assert.equal(v,true)}}}},new AbortController().signal,opts,()=>assert.fail()),/unsafe/);
});
test('entry refuses deployed and non-disposable targets',async()=>{
 await assert.rejects(disposableExportEntry({SHEHNAT_REPORT_MODE:'disposable-local',NODE_ENV:'production'}),/not authorized/);
 await assert.rejects(disposableExportEntry({SHEHNAT_REPORT_MODE:'disposable-local',REPORT_DATABASE_URL:'postgresql://localhost/shehnat_ci_a'}),/isolated/);
});
