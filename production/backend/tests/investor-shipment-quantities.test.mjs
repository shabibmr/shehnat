import test from 'node:test';
import assert from 'node:assert/strict';
import {Pool} from 'pg';
import {readFile} from 'node:fs/promises';
import {randomUUID} from 'node:crypto';
import {readInvestorShipmentQuantities,readInvestorQuantitySummaries} from '../dist/investor-shipment-quantities.js';
import {buildApp} from '../dist/app.js';
const id=n=>'00000000-0000-4000-8000-'+String(n).padStart(12,'0');
const actor=id(1),listing=id(2),version=id(3);
const auth={listingId:listing,listingVersionId:version,expectedCostCents:'12000001'};
const row={listingVersionId:version,dealAmountCents:'12000001',shipments:[
 {number:1,items:[{quantity:'999999999999.123456',unit:'kg',private:'hidden'},{quantity:'2.000000',unit:'container'}]},
 {number:2,items:[]}]};
function fake(access={rows:[{result:auth}]},data={rows:[row]}){
 const calls=[];
 const query=async(sql,args)=>{
  calls.push({sql,args});
  if(/^(BEGIN |COMMIT$|ROLLBACK$)/.test(sql))return {rows:[]};
  if(sql.includes('investor_listing_progress')||sql.includes('investor_holding_progress')){
   if(access instanceof Error)throw access;return access;
  }
  return data;
 };
 return {pool:{connect:async()=>({query,release(){}})},calls};
}
test('quantity reader authorizes current revision before reading exact amounts and mixed units',async()=>{
 const {pool,calls}=fake();
 const out=await readInvestorShipmentQuantities(pool,actor,listing);
 assert.deepEqual(out,{listingId:listing,listingVersionId:version,currency:'USD',dealAmountCents:'12000001',shipments:[
  {number:1,items:[{quantity:'999999999999.123456',unit:'kg'},{quantity:'2.000000',unit:'container'}]},
  {number:2,items:[]}]});
 assert.equal(calls[0].sql,'BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');
 assert.match(calls[1].sql,/investor_listing_progress/);
 assert.deepEqual(calls[1].args,[actor,listing]);
 assert.deepEqual(calls[2].args,[listing,null]);
 assert.match(calls[2].sql,/i.quantity::text/);
 assert.match(calls[2].sql,/v.id=coalesce\(\$2::uuid,l.approved_version_id\)/);
 assert.doesNotMatch(calls[2].sql,/description|listing_parties|SELECT \*/i);
 assert.equal(calls[3].sql,'COMMIT');
});
test('historical quantity reader binds the owned version, never current terms',async()=>{
 const {pool,calls}=fake();
 await readInvestorShipmentQuantities(pool,actor,listing,version);
 assert.match(calls[1].sql,/investor_holding_progress/);
 assert.deepEqual(calls[1].args,[actor,listing,version]);
 assert.deepEqual(calls[2].args,[listing,version]);
 const wrong=fake({rows:[{result:{...auth,listingVersionId:id(9)}}]});
 await assert.rejects(readInvestorShipmentQuantities(wrong.pool,actor,listing,version),/invalid investor shipment quantity/);
 assert.equal(wrong.calls.length,3);
 assert.equal(wrong.calls[2].sql,'ROLLBACK');
});
test('denied actors and missing listings never read item data',async()=>{
 for(const [access,status] of [[Object.assign(new Error('denied'),{code:'42501'}),403],[Object.assign(new Error('missing'),{code:'P0002'}),404],[{rows:[]},404]]){
  const {pool,calls}=fake(access);
  await assert.rejects(readInvestorShipmentQuantities(pool,actor,listing),e=>e.statusCode===status);
  assert.equal(calls.length,3);assert.equal(calls[2].sql,'ROLLBACK');
 }
});
test('invalid persisted quantities and mismatched deal cost fail closed',async()=>{
 for(const quantity of [1,'0','0.000000','-1','1e3','1.1234567','1000000000000.000001']){
  const {pool}=fake(undefined,{rows:[{...row,shipments:[{number:1,items:[{quantity,unit:'kg'}]}]}]});
  await assert.rejects(readInvestorShipmentQuantities(pool,actor,listing),/invalid investor shipment quantity/);
 }
 const {pool}=fake(undefined,{rows:[{...row,dealAmountCents:'12000002'}]});
 await assert.rejects(readInvestorShipmentQuantities(pool,actor,listing),/invalid investor shipment quantity/);
});
test('restricted database login has existing read privilege and rejects unrecognized actor before quantity read',{skip:!process.env.RESTRICTED_ONBOARDING_DATABASE_URL},async()=>{
 const pool=new Pool({connectionString:process.env.RESTRICTED_ONBOARDING_DATABASE_URL});
 try{
  const acl=(await pool.query("SELECT has_table_privilege(current_user,'public.shipment_items','SELECT') AS readable,has_table_privilege(current_user,'public.shipment_items','INSERT,UPDATE,DELETE') AS writable")).rows[0];
  assert.equal(acl.readable,true);assert.equal(acl.writable,false);
  await assert.rejects(readInvestorShipmentQuantities(pool,crypto.randomUUID(),crypto.randomUUID()),e=>e.statusCode===403);
  await assert.rejects(readInvestorShipmentQuantities(pool,crypto.randomUUID(),crypto.randomUUID(),crypto.randomUUID()),e=>e.statusCode===403);
 }finally{await pool.end();}
});

test('more than 20 shipments or 100 items is rejected, never truncated',async()=>{
 const item={quantity:'1',unit:'kg'};
 const shipments=(count,items)=>Array.from({length:count},(_,i)=>({number:i+1,items:Array(items).fill(item)}));
 const read=value=>readInvestorShipmentQuantities(fake(undefined,{rows:[{...row,shipments:value}]}).pool,actor,listing);
 assert.equal((await read(shipments(20,100))).shipments.length,20);
 await assert.rejects(read(shipments(21,1)),/invalid investor shipment quantity/);
 await assert.rejects(read(shipments(1,101)),/invalid investor shipment quantity/);
});
test('a current read must match the version the authorizer reported',async()=>{
 const {pool}=fake({rows:[{result:{...auth,listingVersionId:id(9)}}]});
 await assert.rejects(readInvestorShipmentQuantities(pool,actor,listing),/invalid investor shipment quantity/);
});

test('card summaries keep three lines, count the rest and leave a refused pair out',async()=>{
 const items=Array.from({length:5},(_,i)=>({quantity:String(i+1),unit:'kg'}));
 const calls=[];
 const query=async(sql,args)=>{
  calls.push(sql);
  if(sql.includes('investor_listing_progress')){
   if(args[1]===id(8))throw Object.assign(new Error('missing'),{code:'P0002'});
   return {rows:[{result:{...auth,listingId:args[1]}}]};
  }
  if(sql.includes('FROM public.listings'))return {rows:[{...row,shipments:[{number:1,items}]}]};
  return {rows:[]};
 };
 const out=await readInvestorQuantitySummaries({connect:async()=>({query,release(){}})},actor,[{listingId:id(8)},{listingId:listing}]);
 assert.deepEqual(out,{items:[{listingId:listing,listingVersionId:version,lines:items.slice(0,3),moreLines:2}]});
 assert.equal(calls[0],'BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');
 assert.equal(calls.filter(s=>s==='ROLLBACK TO SAVEPOINT pair').length,1);
 assert.equal(calls.filter(s=>s==='COMMIT').length,1);
});

const db=process.env.DATABASE_URL,restricted=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
function disposable(url){
 const address=new URL(url);
 assert.ok(['localhost','127.0.0.1','[::1]'].includes(address.hostname),'quantity fixture must use local disposable PostgreSQL');
 assert.ok(['/shehnat_ci','/adm006_validation'].includes(address.pathname),'quantity fixture must use a recognized CI database');
 return address;
}
test('restricted real quantity read binds approved live and owned holding versions, rejects nonowner and stale version',{skip:!db||!restricted},async()=>{
 const ownerAddress=disposable(db),runtimeAddress=disposable(restricted);
 assert.equal(runtimeAddress.pathname,ownerAddress.pathname);
 assert.equal(runtimeAddress.port,ownerAddress.port);
 const owner=new Pool({connectionString:db}),runtime=new Pool({connectionString:restricted});
 const fixtureTable='ci_investor_quantity_fixture';
 const gateSql="SELECT key,value FROM public.system_settings WHERE key='finance.internal_funding_enabled'";
 const countsSql="SELECT (SELECT count(*) FROM public.ledger_transactions)::text journals,(SELECT count(*) FROM public.contributions)::text contributions,(SELECT count(*) FROM public.outbox_events)::text outbox";
 try{
  const gates=(await owner.query(gateSql)).rows;
  assert.deepEqual(gates,[{key:'finance.internal_funding_enabled',value:false}]);
  // Reuse the established disposable funding fixture; stop before the
  // second investor contributes or any shipment/sale gate is touched.
  // Only the local synthetic funding setup temporarily enables its gate.
  const template=await readFile(new URL('../../../database/tests/sale_receipt_race_fixture.sql',import.meta.url),'utf8');
  const definition=template.split('\n')[1];
  assert.match(definition,/^CREATE TABLE public\.ci_sale_race_fixture\(/);
  const stop=" denied:=false;\n BEGIN PERFORM fund_listing(listing_id_v,other_user,'investor',5001,'oversubscription');";
  const anchor=' PERFORM trade_submit_draft(listing_id_v,manager_user,2);';
  assert.equal(template.split(stop).length,2);
  assert.equal(template.split(anchor).length,2);
  const setup=template.split(stop)[0]
   .replace(definition,'CREATE TABLE public.'+fixtureTable+'(listing_id uuid,version_id uuid,investor_id uuid,other_id uuid,manager_id uuid);')
   .replaceAll('ci_sale_race_fixture',fixtureTable)
   .replace(anchor,`
 INSERT INTO shipment_items(shipment_id,description,quantity,unit) VALUES
 (shipment_id_v,'Synthetic confidential description',999999999999.123456,'kg'),
 (shipment_id_v,'Synthetic other item',2,'container'),
 (second_shipment,'Synthetic second shipment',0.000001,'tonne');
 `+anchor)+`
 INSERT INTO ${fixtureTable} VALUES(listing_id_v,version_id_v,investor_user,other_user,manager_user);
 UPDATE system_settings SET value='false'::jsonb WHERE key='finance.internal_funding_enabled';
 END $$;
 COMMIT;
 `;
  await owner.query(setup);
  assert.deepEqual((await owner.query(gateSql)).rows,gates);
  const f=(await owner.query('SELECT * FROM public.'+fixtureTable)).rows[0];
  assert.ok(f);
  const before=(await owner.query(countsSql)).rows[0];
  const current=await readInvestorShipmentQuantities(runtime,f.other_id,f.listing_id);
  assert.equal(current.listingId,f.listing_id);
  assert.equal(current.listingVersionId,f.version_id);
  assert.equal(current.currency,'USD');
  assert.equal(current.dealAmountCents,'100001');
  assert.deepEqual(current.shipments.map(s=>({number:s.number,items:[...s.items].sort((a,b)=>a.unit.localeCompare(b.unit))})),[
   {number:1,items:[{quantity:'2.000000',unit:'container'},{quantity:'999999999999.123456',unit:'kg'}]},
   {number:2,items:[{quantity:'0.000001',unit:'tonne'}]},
  ]);
  assert.deepEqual(await readInvestorShipmentQuantities(runtime,f.investor_id,f.listing_id,f.version_id),current);
  await assert.rejects(readInvestorShipmentQuantities(runtime,f.other_id,f.listing_id,f.version_id),e=>e.statusCode===404);
  await assert.rejects(readInvestorShipmentQuantities(runtime,f.investor_id,f.listing_id,randomUUID()),e=>e.statusCode===404);
  await assert.rejects(readInvestorShipmentQuantities(runtime,f.manager_id,f.listing_id),e=>e.statusCode===404);
  await assert.rejects(readInvestorShipmentQuantities(runtime,f.other_id,randomUUID()),e=>e.statusCode===404);
  assert.deepEqual((await owner.query(countsSql)).rows[0],before);
  assert.deepEqual((await owner.query(gateSql)).rows,gates);

  const config={databaseUrl:db,issuer:'https://quantity-ci.invalid/',audience:'ci',jwksUrl:'https://quantity-ci.invalid/jwks',port:8080,swagger:false};
  const app=await buildApp(config,runtime,async token=>({issuer:config.issuer,subject:token,email:'quantity@example.invalid',emailVerified:true}));
  try{
  const signIn=async userId=>{
   const subject=randomUUID();
   await owner.query('UPDATE users SET oidc_issuer=$1,oidc_subject=$2 WHERE id=$3',[config.issuer,subject,userId]);
   return {authorization:'Bearer '+subject};
  };
  const staffId=(await owner.query("SELECT id FROM users WHERE account_type='staff' AND status='active' LIMIT 1")).rows[0].id;
  const holder=await signIn(f.investor_id),nonHolder=await signIn(f.other_id),manager=await signIn(f.manager_id),staff=await signIn(staffId);
  const url='/api/v1/listings/'+f.listing_id+'/quantities';
  const get=(headers,query='',target=url)=>app.inject({url:target+query,headers});
  const status=async(expected,...args)=>{const r=await get(...args);assert.equal(r.statusCode,expected,r.body);return r;};
  for(const headers of [holder,nonHolder]){
   const r=await status(200,headers);
   assert.equal(r.headers['cache-control'],'no-store');
   assert.deepEqual(r.json(),current);
  }
  assert.deepEqual((await status(200,holder,'?versionId='+f.version_id)).json(),current);
  await status(404,nonHolder,'?versionId='+f.version_id);
  await status(404,holder,'?versionId='+randomUUID());
  await status(404,manager);
  await status(404,nonHolder,'','/api/v1/listings/'+randomUUID()+'/quantities');
  await status(403,staff);
  await status(401,{});
  await status(400,holder,'?versionId=bad');
  await status(400,holder,'','/api/v1/listings/bad/quantities');

  const batch=(headers,items)=>app.inject({method:'POST',url:'/api/v1/listings/quantities',headers,payload:{items}});
  const unknown=randomUUID(),mine={listingId:f.listing_id,versionId:f.version_id};
  const page=await batch(holder,[{listingId:unknown},mine,{listingId:f.listing_id}]);
  assert.equal(page.statusCode,200,page.body);
  assert.equal(page.headers['cache-control'],'no-store');
  assert.deepEqual(page.json().items.map(i=>[i.listingId,i.listingVersionId,i.lines.length,i.moreLines]),
   [[f.listing_id,f.version_id,3,0],[f.listing_id,f.version_id,3,0]]);
  assert.deepEqual((await batch(nonHolder,[mine])).json(),{items:[]});
  assert.deepEqual((await batch(manager,[{listingId:f.listing_id}])).json(),{items:[]});
  assert.equal((await batch(staff,[mine])).statusCode,403);
  assert.equal((await batch({},[mine])).statusCode,401);
  assert.equal((await batch(holder,[])).statusCode,400);
  assert.equal((await batch(holder,Array(101).fill(mine))).statusCode,400);
  assert.equal((await batch(holder,[{listingId:'bad'}])).statusCode,400);

  // A portfolio row reports the cost of the version the holding was bought on,
  // even if another version is later the approved one. A live listing's identity
  // is immutable, so only this disposable database forces that state.
  const forced=await owner.connect();
  try{
   await forced.query('BEGIN');
   await forced.query("SET LOCAL session_replication_role='replica'");
   const newer=(await forced.query(`INSERT INTO listing_versions SELECT (jsonb_populate_record(v,jsonb_build_object('id',$2::text,'revision',v.revision+1,'funding_target_cents',200000))).* FROM listing_versions v WHERE v.id=$1 RETURNING id`,[f.version_id,randomUUID()])).rows[0].id;
   await forced.query('UPDATE listings SET approved_version_id=$1 WHERE id=$2',[newer,f.listing_id]);
   await forced.query('COMMIT');
  }finally{forced.release();}
  const list=await app.inject({url:'/api/v1/me/portfolio',headers:holder});
  assert.equal(list.statusCode,200,list.body);
  assert.deepEqual(list.json().items.map(i=>[i.listing_version_id,i.deal_amount_cents]),[[f.version_id,'100001']]);
  const one=await app.inject({url:'/api/v1/me/portfolio/'+f.listing_id+'?versionId='+f.version_id,headers:holder});
  assert.equal(one.statusCode,200,one.body);
  assert.equal(one.json().deal_amount_cents,'100001');

  // The holding keeps its own quantities; the newer version has none recorded.
  assert.deepEqual((await status(200,holder,'?versionId='+f.version_id)).json(),current);
  const newest=(await status(200,holder)).json();
  assert.notEqual(newest.listingVersionId,f.version_id);
  assert.equal(newest.dealAmountCents,'200000');
  assert.deepEqual(newest.shipments,[]);

  // Stored data past the limit is a safe 503 with nothing disclosed.
  const extra=await owner.connect();
  try{
   await extra.query('BEGIN');
   await extra.query("SET LOCAL session_replication_role='replica'");
   await extra.query(`INSERT INTO shipment_items(shipment_id,description,quantity,unit) SELECT s.id,'Synthetic',1,'kg' FROM shipments s,generate_series(1,100) WHERE s.listing_version_id=$1 AND s.shipment_number=1`,[f.version_id]);
   await extra.query('COMMIT');
  }finally{extra.release();}
  const broken=await status(503,holder,'?versionId='+f.version_id);
  assert.deepEqual(Object.keys(broken.json()).sort(),['code','requestId']);
  assert.equal(broken.json().code,'quantities_unavailable');
  }finally{await app.close();}
 }finally{
  await owner.query('DROP TABLE IF EXISTS public.'+fixtureTable);
  await runtime.end();await owner.end();
 }
});
