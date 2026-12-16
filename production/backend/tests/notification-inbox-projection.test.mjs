import {test} from 'node:test';
import assert from 'node:assert/strict';
import {Pool} from 'pg';
import {acknowledgeNotification,projectNotificationInbox,projectNotificationRead} from '../dist/notifications.js';
const id='00000000-0000-7000-8000-000000000002',older='00000000-0000-7000-8000-000000000001',date='2026-12-12T00:00:00.123456+00:00';
const row={id,created_at:date,delivered_at:date,read_at:null,notice:'account_notice'};
const page={items:[row],nextCursor:null,unreadCount:'1'};
test('customer notification projection strips all private DB fields and preserves exact count',()=>{
 const result=projectNotificationInbox({...page,items:[{...row,payload:{secret:'private'},recipient_user_id:older,template_code:'private',lease_token:older,notice:'kyc.approved'}],private:'secret'});
 assert.deepEqual(result,{...page,items:[{...row,notice:'kyc.approved'}]});
 const before='00000000-0000-7000-8000-000000000003';
 assert.deepEqual(projectNotificationInbox({...page,unreadCount:'9007199254740993'},before),{...page,unreadCount:'9007199254740993'});
 assert.deepEqual(projectNotificationInbox({...page,items:[{...row,payload:{secret:'private'},template_code:'synthetic'}]}),page);
 assert.throws(()=>projectNotificationInbox({...page,items:[{...row,notice:'secret'}]}),/notification_inbox_unavailable/);
 assert.deepEqual(projectNotificationRead({id,readAt:date,provider_reference:'secret'},id),{id,readAt:date});
});
test('customer notification projection refuses invalid cursors, duplicate rows, unread violations and mismatched receipts',()=>{
 for(const invalid of [{...page,items:[row,row]},{...page,nextCursor:older},{...page,unreadCount:1},{...page,items:[{...row,delivered_at:null}]},{...page,items:[{...row,read_at:date}]},{...page,items:[{...row,created_at:'December 12'}]}]){
  assert.throws(()=>projectNotificationInbox(invalid,undefined,true),/notification_inbox_unavailable/);
 }
 assert.throws(()=>projectNotificationInbox(page,id),/notification_inbox_unavailable/);
 assert.throws(()=>projectNotificationRead({id:older,readAt:date},id),/notification_inbox_unavailable/);
});

test('read receipt validation rolls back malformed response before commit',async()=>{
 const calls=[],releases=[];
 const pool={async connect(){return {async query(sql,args){calls.push([sql,args]);return {rows:sql.startsWith('SELECT')?[{result:{id:older,readAt:date}}]:[]}},release(discard){releases.push(discard)}}}};
 await assert.rejects(acknowledgeNotification(pool,older,id),/notification_inbox_unavailable/);
 assert.deepEqual(calls.map(x=>x[0]),['BEGIN ISOLATION LEVEL READ COMMITTED','SELECT public.investor_notification_read($1,$2) result','ROLLBACK']);
 assert.deepEqual(releases,[undefined]);
});
const runtimeUrl=process.env.RESTRICTED_ONBOARDING_DATABASE_URL,ownerUrl=process.env.DATABASE_URL;
test('restricted inbox read locks actor, rolls back and replays first receipt across sessions',{skip:!runtimeUrl||!ownerUrl},async()=>{
 const db=new URL(ownerUrl),restricted=new URL(runtimeUrl);
 assert.equal(process.env.GITHUB_ACTIONS,'true');assert.equal(db.hostname,'127.0.0.1');assert.equal(restricted.hostname,db.hostname);assert.equal(restricted.port,db.port);assert.equal(db.port,process.env.CI_PG_PORT);assert.equal(restricted.pathname,db.pathname);assert.ok(['/shehnat_ci','/adm006_validation'].includes(db.pathname));
 const owner=new Pool({connectionString:ownerUrl}),runtime=new Pool({connectionString:runtimeUrl});
 let u,p,n;let lock,first,second;
 try{
  u=(await owner.query("INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','customer','active') RETURNING id")).rows[0].id;
  p=(await owner.query("INSERT INTO parties(user_id,party_number,first_name,display_name,status,kyc_status) VALUES($1,left(uuidv7()::text,30),'Synthetic','Inbox concurrency','active','pending') RETURNING id",[u])).rows[0].id;
  n=(await owner.query("INSERT INTO notifications(recipient_user_id,channel,template_code,dedupe_key,status,delivered_at) VALUES($1,'in_app','synthetic',uuidv7()::text,'delivered',now()) RETURNING id",[u])).rows[0].id;
  lock=await owner.connect();first=await runtime.connect();second=await runtime.connect();
  const read=c=>c.query('SELECT public.investor_notification_read($1,$2) result',[u,n]);
  const persisted=async()=>(await owner.query('SELECT read_at FROM notifications WHERE id=$1',[n])).rows[0].read_at;
  for(const [table,key] of [['users',u],['parties',p]]){
   await lock.query('BEGIN');
   try{await lock.query('SELECT id FROM '+table+' WHERE id=$1 FOR UPDATE',[key]);await assert.rejects(read(first),e=>e.code==='55P03');assert.equal(await persisted(),null)}finally{await lock.query('ROLLBACK')}
  }
  // Reverse lock direction: an acknowledgement holds actor locks until commit.
  // A concurrent suspension must not pass those locks.
  const effects=async()=> (await owner.query("SELECT count(*)::text AS total FROM outbox_events WHERE aggregate_id=ANY($1::uuid[])",[[u,p,n]])).rows[0].total;
  const beforeEffects=await effects();
  await first.query('BEGIN');
  await read(first);
  await lock.query('BEGIN');
  try{
   await assert.rejects(lock.query('SELECT id FROM users WHERE id=$1 FOR UPDATE NOWAIT',[u]),e=>e.code==='55P03');
  }finally{await lock.query('ROLLBACK')}
  await lock.query('BEGIN');
  try{
   await assert.rejects(lock.query('SELECT id FROM parties WHERE id=$1 FOR UPDATE NOWAIT',[p]),e=>e.code==='55P03');
  }finally{await lock.query('ROLLBACK')}
  assert.equal(await persisted(),null);
  await first.query('ROLLBACK');
  assert.equal(await persisted(),null);
  assert.equal(await effects(),beforeEffects);
  // Revocation wins the lock race, then rolls back: the same read remains legal.
  await lock.query('BEGIN');
  await lock.query("UPDATE users SET status='suspended' WHERE id=$1",[u]);
  await assert.rejects(read(first),e=>e.code==='55P03');
  await lock.query('ROLLBACK');
  await first.query('BEGIN');
  await read(first);assert.equal(await persisted(),null);await first.query('ROLLBACK');assert.equal(await persisted(),null);
  assert.equal(await effects(),beforeEffects);
  await first.query('BEGIN');
  const original=(await read(first)).rows[0].result;
  await second.query("SET lock_timeout='5s'");
  const waiting=read(second);waiting.catch(()=>{});
  await first.query('COMMIT');
  const replay=(await waiting).rows[0].result;
  assert.deepEqual(replay,original);assert.ok(await persisted());
  assert.equal(await effects(),beforeEffects);
  await lock.query('BEGIN');
  await lock.query("UPDATE users SET status='suspended' WHERE id=$1",[u]);
  await assert.rejects(read(first),e=>e.code==='55P03');
  await lock.query('COMMIT');
  await assert.rejects(read(first),e=>e.code==='42501');
  await assert.rejects(first.query('SELECT public.investor_inbox($1,NULL,false)',[u]),e=>e.code==='42501');
  assert.equal(await effects(),beforeEffects);
 }finally{
  for(const client of [lock,first,second])if(client){try{await client.query('ROLLBACK')}finally{client.release()}}
  if(n)await owner.query('DELETE FROM notifications WHERE id=$1',[n]);
  if(p)await owner.query('DELETE FROM parties WHERE id=$1',[p]);
  if(u)await owner.query('DELETE FROM users WHERE id=$1',[u]);
  await runtime.end();await owner.end();
 }
});

test('snapshot total and page metadata must agree without losing bigint precision',()=>{
 const before='00000000-0000-7000-8000-000000000003';
 for(const total of ['0','2','9223372036854775808'])assert.throws(()=>projectNotificationInbox({...page,unreadCount:total}),/notification_inbox_unavailable/);
 assert.throws(()=>projectNotificationInbox({...page,unreadCount:'0'},before),/notification_inbox_unavailable/);
 assert.throws(()=>projectNotificationInbox({...page,unreadCount:'9223372036854775808'},before),/notification_inbox_unavailable/);
 assert.equal(projectNotificationInbox({...page,unreadCount:'9223372036854775807'},before).unreadCount,'9223372036854775807');
 assert.deepEqual(projectNotificationInbox({items:[],nextCursor:null,unreadCount:'0'}),{items:[],nextCursor:null,unreadCount:'0'});
 const items=Array.from({length:50},(_,i)=>({...row,id:'00000000-0000-7000-8000-'+String(100-i).padStart(12,'0')}));
 const full={items,nextCursor:items.at(-1).id,unreadCount:'50'};
 assert.throws(()=>projectNotificationInbox(full,undefined,true),/notification_inbox_unavailable/);
 assert.deepEqual(projectNotificationInbox({...full,unreadCount:'51'},undefined,true),{...full,unreadCount:'51'});
 assert.deepEqual(projectNotificationInbox(full),full);
});

test('notification metadata rejects normalized impossible dates without losing valid microseconds',()=>{
 for(const bad of ['2026-02-29T00:00:00Z','2026-04-31T00:00:00Z','2026-12-12T24:00:00Z','0000-01-01T00:00:00Z']){
  assert.throws(()=>projectNotificationInbox({...page,items:[{...row,created_at:bad}]}),/notification_inbox_unavailable/);
  assert.throws(()=>projectNotificationRead({id,readAt:bad},id),/notification_inbox_unavailable/);
 }
 const leap='2024-02-29T23:59:59.123456+05:30';assert.deepEqual(projectNotificationRead({id,readAt:leap},id),{id,readAt:leap});
});
