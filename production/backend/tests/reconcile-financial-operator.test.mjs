import {test} from 'node:test';
import assert from 'node:assert/strict';
import {mkdtemp,readFile,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {generateOperatorReport,main} from '../scripts/reconcile-financial.mjs';
test('operator report uses existing single read-only snapshot and noncertifying artifact',async()=>{
 const calls=[];
 const pool={async connect(){return {async query(sql){calls.push(sql);return {rows:sql.includes('pg_current_snapshot')?[{as_of:'2026-12-14T00:00:00Z',snapshot_id:'10:10:'}]:[]}},release(){}}}};
 const directory=await mkdtemp(join(tmpdir(),'shehnat-operator-recon-'));
 try{
  const result=await generateOperatorReport(pool,directory);
  assert.equal(result.releaseCertified,false);
  assert.equal(result.coverage,'partial');
  assert.equal(result.hasExceptions,false);
  assert.equal(result.truncated,false);
  const file=JSON.parse(await readFile(result.path,'utf8'));
  assert.equal(file.sha256,result.sha256);
  assert.equal(file.report.releaseCertified,false);
  assert.match(calls[0],/REPEATABLE READ READ ONLY/);
  assert.equal(calls.at(-1),'COMMIT');
  await assert.rejects(generateOperatorReport(pool,directory),{code:'EEXIST'});
 }finally{await rm(directory,{recursive:true,force:true})}
});
test('operator command refuses runtime database credential fallback',async()=>{
 const messages=[];
 const io={error:s=>messages.push(s),log:s=>messages.push(s)};
 assert.equal(await main(['/tmp'],{DATABASE_URL:'postgres://secret.invalid/db'},io),1);
 assert.match(messages[0],/SHEHNAT_RECONCILIATION_DATABASE_URL/);
 assert.ok(!messages.join('').includes('secret.invalid'));
});
