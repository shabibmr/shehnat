import {test} from 'node:test';import assert from 'node:assert/strict';
import {generateKeyPairSync} from 'node:crypto';
import {fcmMessage,fcmSender,parseServiceAccount} from '../dist/fcm.js';
import {deliverPushBatch,pushCopy} from '../dist/push-worker.js';
import {pushEntry} from '../dist/push-main.js';
import {projectNotificationInbox} from '../dist/notifications.js';

const id='01900000-0000-7000-8000-000000000001';
const message={token:'t'.repeat(30),title:'SHEHNAT',body:'b',notice:'shipment.start',notificationId:id,recordId:id,group:'shipments'};
const account={project_id:'shehnat-test',client_email:'push@shehnat-test.iam.gserviceaccount.com',private_key:generateKeyPairSync('rsa',{modulusLength:2048}).privateKey.export({type:'pkcs8',format:'pem'})};

test('message carries the notice and record id only',()=>{
 const {message:sent}=fcmMessage(message);
 assert.deepEqual(sent.data,{notice:'shipment.start',notificationId:id,recordId:id});
 assert.equal(sent.android.notification.tag,id);
 assert.equal('recordId' in fcmMessage({...message,recordId:null}).message.data,false);
});

test('sender maps FCM answers and reuses its access token',async()=>{
 let tokens=0,status=200,body='';
 const send=fcmSender(parseServiceAccount(JSON.stringify(account)),async url=>{
  if(String(url).includes('oauth2')){tokens++;return Response.json({access_token:'a',expires_in:3600})}
  return new Response(body,{status});
 });
 assert.equal(await send(message),'sent');
 status=404;assert.equal(await send(message),'invalid_token');
 status=400;body='INVALID_ARGUMENT';assert.equal(await send(message),'rejected');
 status=503;assert.equal(await send(message),'retry');
 assert.equal(tokens,1);
});

test('batch finishes each lease; a thrown send is retried',async()=>{
 const finished=[];
 const rows=['shipment.start','withdrawal.paid'].map((template_code,i)=>({id:`d${i}`,lease_token:`l${i}`,token:'x',template_code,notification_id:id,record_id:null}));
 const pool={async query(sql,args){if(sql.includes('push_claim'))return {rows};finished.push(args);return {rows:[]}}};
 let n=0;
 assert.equal(await deliverPushBatch(pool,async()=>{if(n++)throw Error('network');return 'sent'}),2);
 assert.deepEqual(finished,[['d0','l0','sent'],['d1','l1','retry']]);
});

test('wording is fixed and unknown codes stay generic',()=>{
 assert.match(pushCopy('withdrawal.paid').body,/^Withdrawal recorded as paid\./);
 assert.equal(pushCopy('secret.code').notice,'account_notice');
});

test('push worker refuses anything but explicit staging',async()=>{
 for(const env of [{},{SHEHNAT_PUSH_ENABLED:'true'},{SHEHNAT_PUSH_ENABLED:'true',SHEHNAT_RUNTIME_ENV:'production'}])await assert.rejects(pushEntry(env),/not authorized/);
});

test('inbox passes a valid record id and refuses a malformed one',()=>{
 const item=record_id=>({id,created_at:'2026-12-29T00:00:00Z',delivered_at:'2026-12-29T00:00:00Z',read_at:null,notice:'shipment.start',record_id});
 const page=record=>projectNotificationInbox({items:[item(record)],nextCursor:null,unreadCount:'1'});
 assert.equal(page(id).items[0].record_id,id);
 assert.throws(()=>page('nope'));
});
