import {test} from 'node:test';
import assert from 'node:assert/strict';
import {Pool} from 'pg';
import {readFile} from 'node:fs/promises';
import {randomUUID} from 'node:crypto';

const db=process.env.DATABASE_URL,restricted=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
test('PostgreSQL scoped settlement barrier excludes real financial domain commands in both directions',{skip:!db||!restricted},async()=>{
 const address=new URL(db);assert.ok(['localhost','127.0.0.1','[::1]'].includes(address.hostname));assert.ok(['/shehnat_ci','/adm006_validation'].includes(address.pathname));
 const owner=new Pool({connectionString:db}),writer=await owner.connect(),settler=await owner.connect();
 const names=['ci_v11_writer_pending','ci_v11_writer_funding','ci_v11_writer_review','ci_v11_writer_overrun','ci_v11_writer_treasury','ci_v11_writer_proceeds'];
 const template=await readFile(new URL('../../../database/tests/sale_receipt_race_fixture.sql',import.meta.url),'utf8');
 const named=name=>template.replaceAll('ci_sale_race_fixture',name);
 const prefix=(name,anchor,tail)=>{
  const src=named(name);assert.equal(src.split(anchor).length,2);
  return src.split(anchor)[0]+tail+'\nEND $$;\nCOMMIT;\n';
 };
 const counts=async c=>(await c.query(`SELECT
  (SELECT count(*) FROM public.ledger_transactions)::text journals,
  (SELECT count(*) FROM public.contributions)::text contributions,
  (SELECT count(*) FROM public.shipment_sale_receipts)::text receipts,
  (SELECT count(*) FROM public.shipment_expenses)::text expenses,
  (SELECT count(*) FROM public.shipment_amendment_requests)::text amendments,
  (SELECT count(*) FROM public.listing_cancellations)::text cancellations,
  (SELECT count(*) FROM public.approval_actions)::text approvals,
  (SELECT count(*) FROM public.expense_payments)::text payments,
  (SELECT count(*) FROM public.expense_overrun_requests)::text overruns,
  (SELECT count(*) FROM public.sale_proceeds_utilizations)::text proceeds,
  (SELECT count(*) FROM public.funding_requests)::text funding_requests,
  (SELECT count(*) FROM public.contribution_refunds)::text refunds,
  (SELECT count(*) FROM public.ledger_entries)::text entries,
  (SELECT count(*) FROM public.sales_command_journal)::text sales_commands,
  (SELECT count(*) FROM public.audit_logs)::text audit,
  (SELECT count(*) FROM public.outbox_events)::text outbox`)).rows[0];
 const scoped='SELECT public.lock_v11_listing_settlement_sources($1)';
 const exclusive='SELECT pg_try_advisory_xact_lock(public.v11_listing_writer_key($1)) acquired';
 const rollback=async c=>c.query('ROLLBACK').catch(()=>{});
 // Test the actual shared writer barrier in both directions. The exclusive
 // key probe isolates the listing barrier from the shared configuration
 // locks, since gates are enabled only inside the writer transaction.
 // In the reverse direction use the complete scoped executor lock helper.
 const race=async({name,lid,sql,args,gates=[],check})=>{
  const before=await counts(owner);
  try{
   await writer.query('BEGIN');await writer.query("SET LOCAL statement_timeout='5s'");
   if(gates.length)await writer.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=ANY($1)",[gates]);
   await settler.query('BEGIN');await settler.query("SET LOCAL statement_timeout='5s'");
   assert.equal((await settler.query(exclusive,[lid])).rows[0].acquired,true,name);
   await writer.query('SAVEPOINT denied_command');
   await assert.rejects(writer.query(sql,args),e=>e.code==='55P03'&&/listing financial writer busy/.test(e.message),name);
   await writer.query('ROLLBACK TO SAVEPOINT denied_command');await writer.query('RELEASE SAVEPOINT denied_command');
   assert.deepEqual(await counts(writer),before,name+' denied write is atomic');
   await settler.query('ROLLBACK');
   // Same exact request must now work, proving it was not invalid input.
   const result=(await writer.query(sql,args)).rows[0].result;
   await check(result,writer);
   await settler.query('BEGIN');await settler.query("SET LOCAL statement_timeout='5s'");
   await assert.rejects(settler.query(scoped,[lid]),e=>e.code==='55P03'&&/listing settlement source busy/.test(e.message),name);
   await settler.query('ROLLBACK');
   await writer.query('ROLLBACK');
   assert.deepEqual(await counts(owner),before,name+' rollback');
   await settler.query('BEGIN');await settler.query(scoped,[lid]);await settler.query('ROLLBACK');
  }finally{await rollback(writer);await rollback(settler)}
 };
 try{
  // Existing race fixture: live funded listing, pending receipts, one paid
  // expense, pending shipment steps. Add only valid amendment evidence.
  const anchor=' SELECT balance_cents INTO before_balance FROM ledger_balances WHERE account_id=escrow_id;';
  const pending=named(names[0]);assert.equal(pending.split(anchor).length,2);
  await owner.query(pending.replace(anchor,()=>` PERFORM sale_evidence_upload(manager_user,shipment_id_v,'amendment_evidence','writer-amendment.pdf','application/pdf',10,repeat('a',64),replace(uuidv7()::text,'-','')||replace(uuidv7()::text,'-',''),'test');
`+anchor));
  const n=(await owner.query('SELECT * FROM public.ci_v11_writer_pending')).rows[0];assert.ok(n);
  const expense=(await owner.query('SELECT category_id,evidence_version_id FROM public.shipment_expenses WHERE shipment_id=$1 LIMIT 1',[n.shipment_id])).rows[0];
  const amendment=(await owner.query(`SELECT st.id step_id,r.version run_version,e.document_version_id FROM public.shipment_steps st JOIN public.shipment_execution_runs r ON r.shipment_id=st.shipment_id JOIN public.shipment_sale_evidence e ON e.shipment_id=st.shipment_id AND e.purpose='amendment_evidence' WHERE st.shipment_id=$1 AND st.status='pending' ORDER BY st.sequence_no LIMIT 1`,[n.shipment_id])).rows[0];assert.ok(expense&&amendment);
  await race({name:'receipt confirmation',lid:n.listing_id,sql:"SELECT public.sale_receipt_decide($1,$2,1,'confirm','Disposable writer race') result",args:[n.finance_id,n.first_request],gates:['finance.internal_funding_enabled','finance.sale_receipts_enabled'],check:async(r,c)=>{assert.equal(r.status,'confirmed');assert.ok(r.journalId);assert.equal((await c.query('SELECT balance_cents::text n FROM public.ledger_balances WHERE account_id=$1',[n.escrow_id])).rows[0].n,String(BigInt(n.baseline)+40000n))}});
  await race({name:'expense proposal',lid:n.listing_id,sql:"SELECT public.expense_propose($1,$2,NULL,$3,'goods','Disposable writer expense',100,$4,$5) result",args:[n.manager_id,n.shipment_id,expense.category_id,expense.evidence_version_id,'writer-expense-'+randomUUID()],check:async r=>assert.equal(r.status,'proposed')});
  await race({name:'amendment proposal',lid:n.listing_id,sql:"SELECT public.amendment_propose($1,$2,$3,0,$4,'duration','2'::jsonb,'Disposable writer amendment',$5,$6) result",args:[n.manager_id,n.shipment_id,amendment.step_id,amendment.run_version,amendment.document_version_id,'writer-amendment-'+randomUUID()],check:async r=>assert.equal(r.status,'proposed')});

  // Stop the proven fixture after manager deposit, before investor funding
  // or any operational activity. Both funding and cancellation are valid.
  const fundingAnchor=" result:=fund_listing(listing_id_v,investor_user,'investor',75000,'investment-1');";
  await owner.query(prefix(names[1],fundingAnchor,` INSERT INTO ${names[1]}(listing_id,manager_id,finance_id,investor_id,escrow_id) VALUES(listing_id_v,manager_user,staff_id,investor_user,escrow_id);
 UPDATE system_settings SET value='false'::jsonb WHERE key='finance.internal_funding_enabled';`));
  const u=(await owner.query('SELECT * FROM public.ci_v11_writer_funding')).rows[0];assert.ok(u);
  await race({name:'investor funding',lid:u.listing_id,sql:"SELECT public.fund_listing($1,$2,'investor',10000,$3) result",args:[u.listing_id,u.investor_id,'writer-funding-'+randomUUID()],gates:['finance.internal_funding_enabled'],check:async(r,c)=>{assert.ok(r.contributionId);assert.equal((await c.query('SELECT balance_cents::text n FROM public.ledger_balances WHERE account_id=$1',[u.escrow_id])).rows[0].n,'30001')}});
  const version=(await owner.query('SELECT version FROM public.listings WHERE id=$1',[u.listing_id])).rows[0].version;
  await race({name:'cancellation proposal',lid:u.listing_id,sql:"SELECT public.cancellation_command($1,$2,NULL,$3,'propose','Disposable writer cancellation') result",args:[u.finance_id,u.listing_id,version],check:async r=>assert.equal(r.status,'proposed')});

  // Stop before the independent listing review decision, after the existing
  // exposure-limit regression has restored the valid exposure limit.
  const reviewAnchor="  PERFORM listing_decide_review(staff_id,request_id_v,1,'approve',NULL);";
  await owner.query(prefix(names[2],reviewAnchor,` INSERT INTO ${names[2]}(listing_id,manager_id,finance_id,first_request) VALUES(listing_id_v,manager_user,staff_id,request_id_v);`));
  const a=(await owner.query('SELECT * FROM public.ci_v11_writer_review')).rows[0];assert.ok(a);
  await race({name:'listing approval',lid:a.listing_id,sql:"SELECT public.listing_decide_review($1,$2,1,'approve',NULL) result",args:[a.finance_id,a.first_request],check:async r=>assert.equal(r.listingStatus,'approved')});

  // Actual execution/decision paths. Prepare exact domain state in committed
  // disposable fixtures, not by fabricating approval rows or skipping guards.
  const reviewer=(await owner.query('SELECT activated_by id FROM public.shipment_execution_runs WHERE shipment_id=$1',[n.shipment_id])).rows[0].id;
  const approvedExpense=(await owner.query("SELECT public.expense_propose($1,$2,NULL,$3,'goods','Disposable payment race',100,$4,$5) result",[n.manager_id,n.shipment_id,expense.category_id,expense.evidence_version_id,'writer-payment-'+randomUUID()])).rows[0].result;
  const ep=(await owner.query("SELECT public.expense_decide($1,$2,1,'approve','Disposable independent expense approval',NULL) result",[n.finance_id,approvedExpense.id])).rows[0].result;
  assert.equal(ep.status,'approved');
  await race({name:'expense payment',lid:n.listing_id,sql:"SELECT public.expense_decide($1,$2,2,'pay','Disposable writer payment',$3) result",args:[n.finance_id,ep.id,'writer-payment-'+randomUUID()],gates:['finance.internal_funding_enabled','finance.expense_payments_enabled'],check:async(r,c)=>{assert.equal(r.status,'closed');assert.ok(r.journalId);assert.equal((await c.query('SELECT balance_cents::text n FROM public.ledger_balances WHERE account_id=$1',[n.escrow_id])).rows[0].n,String(BigInt(n.baseline)-100n))}});
  const ap=(await owner.query("SELECT public.amendment_propose($1,$2,$3,0,$4,'duration','2'::jsonb,'Disposable amendment decision',$5,$6) result",[n.manager_id,n.shipment_id,amendment.step_id,amendment.run_version,amendment.document_version_id,'writer-amendment-decision-'+randomUUID()])).rows[0].result;
  await race({name:'amendment decision',lid:n.listing_id,sql:"SELECT public.amendment_decide($1,$2,1,'approve','Disposable independent amendment review') result",args:[reviewer,ap.id],gates:['trade.shipment_amendments_enabled','trade.shipment_execution_enabled'],check:async(r,c)=>{assert.equal(r.status,'applied');assert.equal((await c.query('SELECT public.shipment_plan_revision($1) revision',[n.shipment_id])).rows[0].revision,1)}});
  const cancellation=(await owner.query("SELECT public.cancellation_command($1,$2,NULL,$3,'propose','Disposable execution cancellation') result",[u.finance_id,u.listing_id,version])).rows[0].result;
  const ca=(await owner.query("SELECT public.cancellation_command($1,$2,$3,1,'approve','Disposable independent cancellation approval') result",[reviewer,u.listing_id,cancellation.id])).rows[0].result;
  assert.equal(ca.status,'approved');
  await race({name:'cancellation execution',lid:u.listing_id,sql:"SELECT public.cancellation_command($1,$2,$3,2,'execute','Disposable exact refund') result",args:[reviewer,u.listing_id,cancellation.id],gates:['finance.internal_funding_enabled','finance.cancellation_refunds_enabled'],check:async(r,c)=>{assert.equal(r.status,'executed');assert.equal((await c.query('SELECT balance_cents::text n FROM public.ledger_balances WHERE account_id=$1',[u.escrow_id])).rows[0].n,'0');assert.equal((await c.query('SELECT count(*)::int n FROM public.contribution_refunds WHERE listing_id=$1',[u.listing_id])).rows[0].n,1)}});
  const overrunTemplate=await readFile(new URL('../../../database/tests/overrun_race_fixture.sql',import.meta.url),'utf8');
  await owner.query(overrunTemplate.replaceAll('ci_overrun_race_fixture',names[3]));
  const ov=(await owner.query('SELECT * FROM public.ci_v11_writer_overrun')).rows[0];assert.ok(ov);
  await race({name:'Treasury overrun execution',lid:ov.listing_id,sql:"SELECT public.overrun_decide($1,$2,2,'execute','Disposable overrun execution') result",args:[ov.finance_id,ov.first_request],gates:['finance.internal_funding_enabled','finance.treasury_funding_enabled','finance.treasury_overrun_enabled'],check:async(r,c)=>{assert.equal(r.status,'executed');assert.equal(r.shortfallCents,'10999');assert.ok(r.contributionId&&r.journalId);assert.equal((await c.query('SELECT balance_cents::text n FROM public.ledger_balances WHERE account_id=$1',[ov.escrow_id])).rows[0].n,String(BigInt(ov.baseline)+10999n))}});

  // Reuse the existing overdue race fixture's disposable clock simulation.
  // Close its two setup gates before COMMIT rather than leaving them active.
  const treasuryTemplate=await readFile(new URL('../../../database/tests/treasury_race_fixture.sql',import.meta.url),'utf8');
  const treasuryEnd='END $$;\nCOMMIT;';
  assert.equal(treasuryTemplate.split(treasuryEnd).length,2);
  await owner.query(treasuryTemplate.replaceAll('ci_funding_race_fixture',names[4]).replace("'synthetic_funding_test'","'ci_wtr_'||replace(uuidv7()::text,'-','')").replace(treasuryEnd,()=>" UPDATE system_settings SET value='false'::jsonb WHERE key IN ('finance.internal_funding_enabled','finance.treasury_funding_enabled');\n"+treasuryEnd));
  const tr=(await owner.query('SELECT * FROM public.ci_v11_writer_treasury')).rows[0];assert.ok(tr);
  await race({name:'Treasury overdue funding execution',lid:tr.listing_id,sql:"SELECT public.execute_overdue_treasury($1,$2) result",args:[tr.request_id,tr.checker_id],gates:['finance.internal_funding_enabled','finance.treasury_funding_enabled'],check:async(r,c)=>{assert.equal((await c.query('SELECT status FROM public.funding_requests WHERE id=$1',[tr.request_id])).rows[0].status,'executed');assert.equal((await c.query('SELECT balance_cents::text n FROM public.ledger_balances WHERE account_id=$1',[tr.escrow_id])).rows[0].n,'100001')}});

  // Establish a known independent real receipt in this test for the existing
  // cross-listing proceeds denial; do not depend on earlier shell race data.
  await writer.query('BEGIN');
  await writer.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key IN ('finance.internal_funding_enabled','finance.sale_receipts_enabled')");
  const cross=(await writer.query("SELECT public.sale_receipt_decide($1,$2,1,'confirm','Disposable cross-listing source receipt') result",[n.finance_id,n.first_request])).rows[0].result;
  assert.ok(cross.receiptId);
  await writer.query("UPDATE public.system_settings SET value='false'::jsonb WHERE key IN ('finance.internal_funding_enabled','finance.sale_receipts_enabled')");
  await writer.query('COMMIT');
  const proceedsTemplate=await readFile(new URL('../../../database/tests/proceeds_race_fixture.sql',import.meta.url),'utf8');
  const crossAnchor=" SELECT rr.id INTO STRICT cross_receipt FROM shipment_sale_receipts rr JOIN shipment_sales ss ON ss.id=rr.sale_id WHERE ss.invoice_reference='invoice-race';";
  assert.equal(proceedsTemplate.split(crossAnchor).length,2);assert.match(cross.receiptId,/^[0-9a-f-]{36}$/);
  await owner.query(proceedsTemplate.replaceAll('ci_proceeds_race_fixture',names[5]).replace(crossAnchor,()=> " SELECT id INTO STRICT cross_receipt FROM shipment_sale_receipts WHERE id='"+cross.receiptId+"'::uuid;"));
  const pr=(await owner.query('SELECT * FROM public.ci_v11_writer_proceeds')).rows[0];assert.ok(pr);
  await race({name:'proceeds reservation approval',lid:pr.listing_id,sql:"SELECT public.proceeds_decide($1,$2,1,'approve','Disposable proceeds approval') result",args:[pr.finance_id,pr.first_request],gates:['finance.internal_funding_enabled','finance.sale_proceeds_enabled'],check:async(r,c)=>{assert.equal(r.status,'approved');assert.equal((await c.query('SELECT balance_cents::text n FROM public.ledger_balances WHERE account_id=$1',[pr.escrow_id])).rows[0].n,String(pr.baseline))}});

  // Shared metadata still requires an exclusion boundary. An unrelated
  // settings writer must prevent scoped acquisition, then rollback releases it.
  await writer.query('BEGIN');await writer.query("UPDATE public.system_settings SET value=value WHERE key='finance.v11_scoped_settlement_locking_enabled'");
  await settler.query('BEGIN');await assert.rejects(settler.query(scoped,[n.listing_id]),e=>e.code==='55P03');
  await settler.query('ROLLBACK');await writer.query('ROLLBACK');
  // Two complete scoped acquisitions on distinct listings coexist. No
  // global exclusive domain table locks are needed for either acquisition.
  await writer.query('BEGIN');await writer.query(scoped,[n.listing_id]);
  await settler.query('BEGIN');await settler.query(scoped,[u.listing_id]);
  await settler.query('ROLLBACK');await writer.query('ROLLBACK');
  // Exercise a bounded concurrent acquisition workload across all six
  // real fixture listings. Hold every lock until all six have acquired;
  // serial/global-exclusive behavior cannot pass this test. No posting or
  // financial configuration changes are needed for this isolated workload.
  const scopes=[n,u,a,ov,tr,pr].map(x=>x.listing_id);
  assert.equal(new Set(scopes).size,6);
  const workers=[],workloadBefore=await counts(owner),start=performance.now();
  try{
   for(const lid of scopes)workers.push({lid,client:await owner.connect()});
   for(let round=0;round<20;round++){
    const acquired=await Promise.allSettled(workers.map(async({lid,client})=>{
     await client.query('BEGIN');await client.query("SET LOCAL statement_timeout='5s'");
     await client.query(scoped,[lid]);
     const held=(await client.query("SELECT count(*)::int n FROM pg_locks WHERE pid=pg_backend_pid() AND locktype='relation' AND granted AND mode='ShareRowExclusiveLock' AND relation IN ('public.shipments'::regclass,'public.contributions'::regclass,'public.ledger_entries'::regclass)")).rows[0].n;
     assert.equal(held,0);
    }));
    assert.ok(acquired.every(x=>x.status==='fulfilled'),acquired.map(x=>x.status==='rejected'?String(x.reason):x.status).join('; '));
    for(const lid of scopes){
     await writer.query('BEGIN');await writer.query("SET LOCAL statement_timeout='3s'");
     assert.equal((await writer.query(exclusive,[lid])).rows[0].acquired,false);
     await writer.query('ROLLBACK');
    }
    const released=await Promise.allSettled(workers.map(({client})=>client.query('ROLLBACK')));
    assert.ok(released.every(x=>x.status==='fulfilled'));
   }
   for(const lid of scopes){
    await writer.query('BEGIN');assert.equal((await writer.query(exclusive,[lid])).rows[0].acquired,true);await writer.query('ROLLBACK');
   }
  }finally{
   await Promise.all(workers.map(({client})=>rollback(client)));for(const {client} of workers)client.release();
  }
  assert.deepEqual(await counts(owner),workloadBefore);
  console.log('Scoped acquisition workload: 120 acquisitions, 6 overlapping transactions per round, elapsed ms='+Math.round(performance.now()-start));
  const gates=(await owner.query("SELECT key,value FROM public.system_settings WHERE key IN ('finance.internal_funding_enabled','finance.sale_receipts_enabled','finance.v11_general_settlement_execution_enabled','finance.v11_scoped_settlement_locking_enabled')")).rows;
  assert.equal(gates.length,4);assert.ok(gates.every(g=>g.value===false));
 }finally{
  await rollback(writer);await rollback(settler);writer.release();settler.release();
  await owner.query('DROP TABLE IF EXISTS '+names.map(x=>'public.'+x).join(', '));await owner.end();
 }
});
