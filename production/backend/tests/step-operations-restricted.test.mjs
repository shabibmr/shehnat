import test from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import {mkdtemp,mkdir,readFile,readdir,rm,writeFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {Pool} from 'pg';
import Fastify from 'fastify';
import {registerStepOperations} from '../dist/step-operations.js';
import {registerExpenses} from '../dist/expenses.js';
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
  registerExpenses(app,runtime,async token=>({issuer:'https://step-operations-ci.invalid/',subject:token,emailVerified:true,requireStaffMfa:true,secondFactor:'totp'}),store);
  const path=step=>'/api/v1/shipments/'+f.shipment_id+'/steps/'+step;
  const call=(token,method,url,payload)=>app.inject({method,url,headers:{authorization:'Bearer '+token},...(payload?{payload}:{})});
  const check=async(token,method,url,status,payload)=>{const res=await call(token,method,url,payload);assert.equal(res.statusCode,status,res.body);return res};
  const q2='?planRevision=0&executionVersion=2';
  const eligible=await check(f.owner_token,'GET',path(f.second_step)+'/eligible-assignees'+q2,200);
  assert.equal(eligible.headers['cache-control'],'no-store');
  // The integrated suite creates many eligible staff before this fixture.
  // Exercise the actual bounded cursor contract rather than assume the new
  // UUIDv7 actor is on the first page. Keep all authorization assertions.
  const assignees=[...eligible.json().items];let page=eligible.json();
  while(page.hasMore){
   assert.ok(page.items.length>0);
   const cursor=page.items.at(-1).id;
   const response=await check(f.owner_token,'GET',path(f.second_step)+'/eligible-assignees'+q2+'&after='+cursor,200);
   assert.equal(response.headers['cache-control'],'no-store');
   page=response.json();assert.ok(page.items.every(x=>x.id>cursor));
   assignees.push(...page.items);
  }
  assert.equal(new Set(assignees.map(x=>x.id)).size,assignees.length);
  assert.ok(assignees.some(x=>x.id===f.owner_id));
  assert.ok(!assignees.some(x=>x.id===f.finance_id||x.id===f.manager_id));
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
  const receiptUrl=path(f.first_step)+'/evidence/receipt';
  const receiptBody={requestKey:body.requestKey,planRevision:body.planRevision,executionVersion:body.executionVersion,documentType:body.documentType,filename:body.filename,mimeType:body.mimeType,sizeBytes:plaintext.length,sha256:stored[0].sha256};
  const historical=(await check(f.owner_token,'POST',receiptUrl,200,receiptBody)).json();
  assert.equal(historical.documentVersionId,doc);assert.equal(historical.linked,true);assert.equal(historical.currentlyClean,true);assert.equal(historical.executionVersion,2);
  assert.equal('sha256' in historical,false);assert.equal('storageKey' in historical,false);
  await check(f.owner_token,'POST',receiptUrl,409,{...receiptBody,sha256:'0'.repeat(64)});
  await check(f.owner_token,'POST',path(f.second_step)+'/evidence/receipt',404,receiptBody);
  await check(f.finance_token,'POST',receiptUrl,403,receiptBody);
  await check(f.manager_token,'POST',receiptUrl,403,receiptBody);
  const otherOps=(await owner.query("INSERT INTO users(email,password_hash,account_type,status,oidc_issuer,oidc_subject) VALUES($1,'test','staff','active','https://step-operations-ci.invalid/',$2) RETURNING id,oidc_subject",[randomUUID()+'@example.invalid',randomUUID()])).rows[0];
  await owner.query("INSERT INTO user_roles(user_id,role_id) SELECT $1,id FROM roles WHERE code='operations'",[otherOps.id]);
  await check(otherOps.oidc_subject,'POST',receiptUrl,404,receiptBody);
  const historyUrl='/api/v1/shipments/'+f.shipment_id+'/step-evidence-history';
  const history=(await check(f.owner_token,'GET',historyUrl+'?limit=1',200)).json();
  assert.deepEqual(history.items.map(x=>x.documentVersionId),[doc]);assert.equal(history.items[0].linked,true);assert.equal(history.hasMore,false);
  assert.deepEqual((await check(f.owner_token,'GET',historyUrl+'?after='+doc,200)).json().items,[]);
  assert.deepEqual((await check(otherOps.oidc_subject,'GET',historyUrl,200)).json().items,[]);
  await check(f.finance_token,'GET',historyUrl,403);await check(f.manager_token,'GET',historyUrl,403);
  assert.equal((await readdir(storage)).length,1);
  const other=(await check(f.owner_token,'GET',path(f.second_step)+'/evidence?planRevision=0&executionVersion=4',200)).json();assert.deepEqual(other.items,[]);
  await assert.rejects(transition(f.second_step,4,'complete',[{documentType:'inspection_report',documentVersionId:doc}]),e=>e.code==='P0001');
  await assert.rejects(runtime.query('SELECT * FROM public.shipment_step_evidence_uploads'),e=>e.code==='42501');
  assert.equal((await owner.query('SELECT version FROM shipment_execution_runs WHERE shipment_id=$1',[f.shipment_id])).rows[0].version,4);
  // New staff expense proof remains nonfinancial, shipment-bound and clean.
  const expenseUrl='/api/v1/shipments/'+f.shipment_id+'/expense-evidence';
  await check(f.finance_token,'GET',expenseUrl,403);
  await check(f.manager_token,'GET',expenseUrl,403);
  assert.deepEqual((await check(f.owner_token,'GET',expenseUrl,200)).json().items,[]);
  const expenseBody={requestKey:randomUUID(),filename:'expense.pdf',mimeType:'application/pdf',base64:Buffer.from('%PDF-synthetic expense').toString('base64')};
  await check(f.finance_token,'POST',expenseUrl,403,expenseBody);
  await check(f.owner_token,'POST',expenseUrl,422,{...expenseBody,base64:Buffer.from('%PDF-SYNTHETIC_REJECT').toString('base64')});
  const expenseReplies=await Promise.all([call(f.owner_token,'POST',expenseUrl,expenseBody),call(f.owner_token,'POST',expenseUrl,expenseBody)]);
  assert.deepEqual(expenseReplies.map(x=>x.statusCode).sort(),[200,201],expenseReplies.map(x=>x.body).join('\n'));
  const expenseDoc=expenseReplies[0].json().documentVersionId;
  assert.equal(expenseReplies[1].json().documentVersionId,expenseDoc);
  const expensePage=(await check(f.owner_token,'GET',expenseUrl,200)).json();
  assert.deepEqual(expensePage.items.map(x=>x.documentVersionId),[expenseDoc]);
  assert.equal('storageKey' in expensePage.items[0],false);
  assert.equal((await check(f.owner_token,'POST',expenseUrl,200,expenseBody)).json().documentVersionId,expenseDoc);
  await check(f.owner_token,'POST',expenseUrl,409,{...expenseBody,filename:'changed.pdf'});
  assert.equal((await readdir(storage)).length,2);
  const category=(await owner.query('SELECT id FROM expense_categories WHERE is_active ORDER BY id LIMIT 1')).rows[0].id;
  const proposal=(await runtime.query("SELECT public.expense_propose($1,$2,NULL,$3,'unplanned','Synthetic staff evidence',100,$4,$5) result",[f.owner_id,f.shipment_id,category,expenseDoc,randomUUID()])).rows[0].result;
  assert.equal(proposal.status,'proposed');
  const actual=(await owner.query('SELECT shipment_id,status,evidence_version_id,actual_amount_cents::text AS cents FROM shipment_expenses WHERE id=$1',[proposal.id])).rows[0];
  assert.deepEqual(actual,{shipment_id:f.shipment_id,status:'proposed',evidence_version_id:expenseDoc,cents:'100'});
  const secondProposal=(await runtime.query("SELECT public.expense_propose($1,$2,NULL,$3,'unplanned','Synthetic second page',101,$4,$5) result",[f.owner_id,f.shipment_id,category,expenseDoc,randomUUID()])).rows[0].result;
  const expensesUrl='/api/v1/shipments/'+f.shipment_id+'/expenses';
  const firstPage=(await check(f.owner_token,'GET',expensesUrl+'?limit=1',200)).json();
  assert.equal(firstPage.items.length,1);assert.equal(firstPage.hasMore,true);
  const secondPage=(await check(f.owner_token,'GET',expensesUrl+'?limit=1&after='+firstPage.items[0].id,200)).json();
  assert.equal(secondPage.items.length,1);assert.equal(secondPage.hasMore,false);
  assert.deepEqual(new Set([firstPage.items[0].id,secondPage.items[0].id]),new Set([proposal.id,secondProposal.id]));
  assert.equal(firstPage.paidCents,secondPage.paidCents);
  await check(f.owner_token,'GET',expensesUrl+'?after='+randomUUID(),404);
  await check(f.owner_token,'GET',expensesUrl+'?limit=0',400);
  assert.equal((await check(f.manager_token,'GET',expensesUrl+'?limit=1',200)).json().items.length,1);
  await assert.rejects(runtime.query('SELECT * FROM public.shipment_expense_evidence_uploads'),e=>e.code==='42501');
  // Direct privileged fixture writes still cannot bind this internal proof to
  // a foreign shipment or Step. The trigger is independent of HTTP checks.
  const otherShipment=(await owner.query('SELECT id FROM shipments WHERE id<>$1 ORDER BY id LIMIT 1',[f.shipment_id])).rows[0]?.id;
  assert.ok(otherShipment,'disposable database has a distinct shipment');
  await assert.rejects(owner.query("INSERT INTO shipment_expenses(shipment_id,category_id,expense_kind,description,planned_amount_cents,actual_amount_cents,status,created_by,evidence_version_id,request_key) VALUES($1,$2,'unplanned','Synthetic foreign proof',0,100,'proposed',$3,$4,$5)",[otherShipment,category,f.owner_id,expenseDoc,randomUUID()]),e=>e.code==='23514'&&e.message.includes('expense evidence belongs to another shipment'));
  await assert.rejects(owner.query("INSERT INTO shipment_execution_evidence(step_id,document_type,document_version_id,linked_by) VALUES($1,'inspection_report',$2,$3)",[f.second_step,expenseDoc,f.owner_id]),e=>e.code==='23514'&&e.message.includes('expense evidence is not Step evidence'));
  await assert.rejects(owner.query('UPDATE shipment_expense_evidence_uploads SET shipment_id=$2 WHERE document_version_id=$1',[expenseDoc,otherShipment]));
  assert.equal((await owner.query('SELECT shipment_id FROM shipment_expense_evidence_uploads WHERE document_version_id=$1',[expenseDoc])).rows[0].shipment_id,f.shipment_id);
  assert.equal((await owner.query('SELECT count(*)::text AS n FROM ledger_transactions')).rows[0].n,baseline);
 }finally{
  if(app)await app.close();
  try{for(const g of gates)await owner.query('UPDATE system_settings SET value=$2::jsonb WHERE key=$1',[g.key,JSON.stringify(g.value)])}
  finally{await runtime.end();await owner.end();await rm(root,{recursive:true,force:true})}
 }
});
