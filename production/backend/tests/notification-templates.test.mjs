import {test} from 'node:test';import assert from 'node:assert/strict';import {renderNotificationTemplate,notificationTemplateCodes,renderInAppNotificationTemplate,inAppNotificationTemplateCodes} from '../dist/notification-templates.js';import {deliverThroughProvider} from '../dist/external-notification-port.js';
const id='00000000-0000-7000-8000-000000000001';
test('known historical templates are fixed, unknown templates refused',()=>{assert.equal(notificationTemplateCodes.length,34);for(const code of notificationTemplateCodes)assert.match(renderNotificationTemplate(code).body,/current details/);assert.throws(()=>renderNotificationTemplate('__proto__'));assert.throws(()=>renderNotificationTemplate('unknown'))});
test('provider port fails closed without configured adapter; same ID yields same durable key',async()=>{const request={notificationId:id,channel:'email',destinationRef:'opaque:1',templateCode:'withdrawal.approved'};const signal=new AbortController().signal;await assert.rejects(deliverThroughProvider(request,new Map(),signal),/not configured/);const calls=[];const provider={channel:'email',async send(input){calls.push(input);return {status:'accepted',reference:'synthetic-receipt'}}};const map=new Map([['email',provider]]);await deliverThroughProvider(request,map,signal);await deliverThroughProvider(request,map,signal);assert.deepEqual(calls[0],calls[1]);assert.equal(calls[0].idempotencyKey,'shehnat-notification:'+id);assert.equal(Object.keys(calls[0]).sort().join(','),'body,destinationRef,idempotencyKey,title')});

test('new transactional notices are in-app only and use fixed copy',async()=>{
 assert.equal(inAppNotificationTemplateCodes.length,40);
 for(const code of ['shipment.amendment_applied','shipment.delay_reported','shipment.delay_resolved','application.comment','kyc.renewal_due','listing.staff_funded']){
  assert.match(renderInAppNotificationTemplate(code).body,/current details/);
  assert.throws(()=>renderNotificationTemplate(code),/unsupported/);
  await assert.rejects(deliverThroughProvider({notificationId:id,channel:'email',destinationRef:'opaque:1',templateCode:code},new Map([['email',{channel:'email',async send(){assert.fail('external send must not occur')}}]]),new AbortController().signal),/unsupported/);
 }
 assert.throws(()=>renderInAppNotificationTemplate('__proto__'),/unsupported/);
});

test('provider outcome is validated and private adapter fields never escape',async()=>{
 const request={notificationId:id,channel:'email',destinationRef:'opaque:1',templateCode:'withdrawal.approved'};
 const signal=new AbortController().signal;
 for(const outcome of [null,undefined,{}, {status:'accepted',reference:'bad address@example.invalid'},{status:'retryable',code:'private detail'}]){
  await assert.rejects(deliverThroughProvider(request,new Map([['email',{channel:'email',async send(){return outcome}}]]),signal),/invalid provider/);
 }
 const result=await deliverThroughProvider(request,new Map([['email',{channel:'email',async send(){return {status:'accepted',reference:'receipt',private:'secret'}}}]]),signal);
 assert.deepEqual(result,{status:'accepted',reference:'receipt'});
});

test('ambiguous adapter transport errors are sanitized and never converted into delivery receipts',async()=>{const request={notificationId:id,channel:'email',destinationRef:'opaque:1',templateCode:'withdrawal.approved'};let calls=0;const providers=new Map([['email',{channel:'email',async send(){calls++;throw Error('private destination and credentials')}}]]);await assert.rejects(deliverThroughProvider(request,providers,new AbortController().signal),e=>e.message==='provider outcome unavailable');assert.equal(calls,1)});

test('provider selection cannot mutate the validated delivery identity',async()=>{const request={notificationId:id,channel:'email',destinationRef:'opaque:1',templateCode:'withdrawal.approved'};const calls=[];const provider={channel:'email',async send(input){calls.push(input);return {status:'accepted',reference:'receipt'}}};const providers={get(channel){assert.equal(channel,'email');request.notificationId='changed';request.destinationRef='changed';request.channel='push';return provider}};await deliverThroughProvider(request,providers,new AbortController().signal);assert.equal(calls.length,1);assert.equal(calls[0].idempotencyKey,'shehnat-notification:'+id);assert.equal(calls[0].destinationRef,'opaque:1')});
