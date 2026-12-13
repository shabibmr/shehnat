import test from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import {mkdtemp,mkdir,readFile,readdir,rm,writeFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {Pool} from 'pg';
import Fastify from 'fastify';
import {registerStepOperations} from '../dist/step-operations.js';
import {ApiError} from '../dist/auth.js';
import {evidenceStore} from '../dist/kyc-evidence.js';
import {assertRestrictedRuntime} from '../dist/db.js';

const runtimeUrl=process.env.RESTRICTED_ONBOARDING_DATABASE_URL,ownerUrl=process.env.DATABASE_URL;
function disposable(url){
 const u=new URL(url);assert.ok(['127.0.0.1','localhost','[::1]'].includes(u.hostname));
 assert.ok(['/shehnat_ci','/adm006_validation'].includes(u.pathname));return u;
}
test('restricted PostgreSQL HTTP Step evidence: concurrent replay, encrypted storage, scanner rejection, cross-Step isolation and role scope',{skip:!runtimeUrl||!ownerUrl},async()=>{
 const a=disposable(runtimeUrl),b=disposable(ownerUrl);assert.equal(a.host,b.host);assert.equal(a.pathname,b.pathname);assert.equal(a.username,'shehnat_ci_onboarding');
 const owner=new Pool({connectionString:ownerUrl}),runtime=new Pool({connectionString:runtimeUrl});
 const root=await mkdtemp(join(tmpdir(),'shehnat-step-ops-'));const storage=join(root,'storage'),scanner=join(root,'synthetic-scanner');
 let app,gates=[];
 try{
  await assertRestrictedRuntime(runtime);
  gates=(await owner.query("SELECT key,value FROM system_settings WHERE key IN ('trade.shipment_execution_enabled','finance.internal_funding_enabled')")).rows;
  assert.equal(gates.length,2);
  const setup=await owner.connect();let f;
  try{const sql=await readFile(new URL('../../../database/tests/step_operations_http_fixture.sql',import.meta.url),'utf8');const results=await setup.query(sql);f=results.at(-1).rows[0];assert.ok(f)}
  catch(e){await setup.query('ROLLBACK').catch(()=>{});throw e}
  finally{setup.release()}
  await mkdir(storage);
  // Synthetic scanner process for integration tests; production ClamAV
  // behavior remains covered separately, never use real malware in fixtures.
  await writeFile(scanner,'#!/bin/sh\ninput=$(cat)\ncase "$input" in *SYNTHETIC_REJECT*) exit 1;; esac\nexit 0\n',{mode:0o700});
  const store=evidenceStore({KYC_STORAGE_DIR:storage,KYC_ENCRYPTION_KEY_HEX:'a'.repeat(64),KYC_ENCRYPTION_KEY_ID:'ci-step-key',KYC_CLAMSCAN_PATH:scanner});
  assert.ok(store);
  app=Fastify({ajv:{customOptions:{coerceTypes:false,removeAdditional:false}}});
  app.setErrorHandler((e,req,reply)=>reply.code(e instanceof ApiError?e.statusCode:e.statusCode??500).send({code:e instanceof ApiError?e.code:'internal_error',requestId:req.id}));
  registerStepOperations(app,runtime,async token=>({issuer:'https://step-operations-ci.invalid/',subject:token,emailVerified:true,requireStaffMfa:true,secondFactor:'totp'}),store);
  const path=step=>'/api/v1/shipments/'+f.shipment_id+'/steps/'+step;
  const call=(token,method,url,payload)=>app.inject({method,url,headers:{authorization:'Bearer '+token},...(payload?{payload}:{})});
  const check=async(token,method,url,status,payload)=>{const res=await call(token,method,url,payload);assert.equal(res.statusCode,status,res.body);return res};
  const q2='?planRevision=0&executionVersion=2';
  const eligible=await check(f.owner_token,'GET',path(f.second_step)+'/eligible-assignees'+q2,200);
  assert.equal(eligible.headers['cache-control'],'no-store');assert.ok(eligible.json().items.some(x=>x.id===f.owner_id));assert.ok(!eligible.json().items.some(x=>x.id===f.finance_id||x.id===f.manager_id));
  await check(f.finance_token,'GET',path(f.second_step)+'/eligible-assignees'+q2,403);
  await check(f.manager_token,'GET',path(f.second_step)+'/eligible-assignees'+q2,403);
  await check(f.owner_token,'GET',path(f.first_step)+'/evidence?planRevision=0&executionVersion=1',409);
  await check(f.finance_token,'GET',path(f.first_step)+'/evidence'+q2,403);
  const initial=(await check(f.owner_token,'GET',path(f.first_step)+'/evidence'+q2,200)).json();
  assert.deepEqual(initial.requirements,[{documentType:'inspection_report',required:true}]);assert.deepEqual(initial.items,[]);
  const plaintext=Buffer.from('%PDF-synthetic inspection');
  const body={planRevision:0,executionVersion:2,documentType:'inspection_report',requestKey:randomUUID(),filename:'inspection.pdf',mimeType:'application/pdf',base64:plaintext.toString('base64')};
  await check(f.owner_token,'POST',path(f.first_step)+'/evidence',422,{...body,requestKey:randomUUID(),base64:Buffer.from('%PDF-SYNTHETIC_REJECT').toString('base64')});
  assert.deepEqual(await readdir(storage),[]);
  await check(f.finance_token,'POST',path(f.first_step)+'/evidence',403,body);
  await check(f.owner_token,'POST',path(f.second_step)+'/evidence',409,body);
  const baseline=(await owner.query('SELECT count(*)::text AS n FROM ledger_transactions')).rows[0].n;
  const replies=await Promise.all([call(f.owner_token,'POST',path(f.first_step)+'/evidence',body),call(f.owner_token,'POST',path(f.first_step)+'/evidence',body)]);
  assert.deepEqual(replies.map(x=>x.statusCode).sort(),[200,201],replies.map(x=>x.body).join('\n'));
  const receipts=replies.map(x=>x.json()),doc=receipts[0].documentVersionId;
  assert.equal(receipts[1].documentVersionId,doc);assert.deepEqual(receipts.map(x=>x.replayed).sort(),[false,true]);
  const stored=(await owner.query('SELECT v.storage_key,v.encryption_key_id,v.sha256,e.step_id FROM shipment_step_evidence_uploads e JOIN document_versions v ON v.id=e.document_version_id WHERE e.uploaded_by=$1 AND e.request_key=$2',[f.owner_id,body.requestKey])).rows;
  assert.equal(stored.length,1);assert.equal(stored[0].step_id,f.first_step);assert.deepEqual(await readdir(storage),[stored[0].storage_key]);
  assert.ok(!(await readFile(join(storage,stored[0].storage_key))).includes(plaintext));
  assert.deepEqual(await store.read(stored[0].storage_key,stored[0].encryption_key_id,stored[0].sha256),plaintext);
  const recovered=(await check(f.owner_token,'POST',path(f.first_step)+'/evidence',200,body)).json();assert.equal(recovered.documentVersionId,doc);assert.equal(recovered.replayed,true);
  await check(f.owner_token,'POST',path(f.first_step)+'/evidence',409,{...body,filename:'different.pdf'});
  assert.deepEqual(await readdir(storage),[stored[0].storage_key]);
  const evidence=(await check(f.owner_token,'GET',path(f.first_step)+'/evidence'+q2,200)).json();
  assert.equal(evidence.items[0].documentVersionId,doc);assert.equal('storageKey' in evidence.items[0],false);
  assert.equal((await owner.query('SELECT version FROM shipment_execution_runs WHERE shipment_id=$1',[f.shipment_id])).rows[0].version,2);
  const transition=(step,version,action,evidence)=>runtime.query('SELECT public.shipment_execute($1,$2,$3,$4,$5,$6::jsonb)',[f.owner_id,f.shipment_id,step,version,action,JSON.stringify(evidence)]);
  await transition(f.first_step,2,'complete',[{documentType:'inspection_report',documentVersionId:doc}]);
  await transition(f.second_step,3,'start',[]);
  const other=(await check(f.owner_token,'GET',path(f.second_step)+'/evidence?planRevision=0&executionVersion=4',200)).json();assert.deepEqual(other.items,[]);
  await assert.rejects(transition(f.second_step,4,'complete',[{documentType:'inspection_report',documentVersionId:doc}]),e=>e.code==='P0001');
  await assert.rejects(runtime.query('SELECT * FROM public.shipment_step_evidence_uploads'),e=>e.code==='42501');
  assert.equal((await owner.query('SELECT version FROM shipment_execution_runs WHERE shipment_id=$1',[f.shipment_id])).rows[0].version,4);
  assert.equal((await owner.query('SELECT count(*)::text AS n FROM ledger_transactions')).rows[0].n,baseline);
 }finally{
  if(app)await app.close();
  try{for(const g of gates)await owner.query('UPDATE system_settings SET value=$2::jsonb WHERE key=$1',[g.key,JSON.stringify(g.value)])}
  finally{await runtime.end();await owner.end();await rm(root,{recursive:true,force:true})}
 }
});
