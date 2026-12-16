import {test} from 'node:test';
import assert from 'node:assert/strict';
import {createMonitoringEvidenceCollector} from '../scripts/a09-monitoring-evidence.mjs';
const families=['registration','local','financial','domain','unhandled'],required=['registration','local','financial','domain','queue'];
const now=Date.parse('2026-12-15T00:00:00.000Z');
const config=()=>({collectorId:'a'.repeat(32),workerInstanceId:'b'.repeat(32),maxCollectionMs:100,maxObservationAgeMs:1000,thresholds:{maxSampleAgeMs:1000,families:Object.fromEntries(families.map(f=>[f,{backlog:'10',oldestBacklogAgeMs:'1000',exhausted:'0',dead:'0'}]))}});
function sample(sequence=1,at=now){
 return {collectorId:'a'.repeat(32),workerInstanceId:'b'.repeat(32),sequence,startedAtMs:at-10,finishedAtMs:at,workerObservedAtMs:at,queue:{sampledAt:new Date(at).toISOString(),families:families.map(family=>({family,backlog:'0',ready:'0',delayed:'0',leased:'0',exhausted:'0',dead:'0',oldestBacklogAgeMs:null}))},worker:{state:'active',families:Object.fromEntries(required.map(f=>[f,'active'])),processLocal:true}};
}
test('a09 monitoring fresh observations yield sanitized local evidence only',()=>{
 const c=createMonitoringEvidenceCollector(config()),s=sample();s.worker.error='private-token';s.queue.payload='private-data';
 const r=c.collect(s,now);assert.equal(r.state,'healthy');assert.equal(r.supervisionVerified,false);assert.equal(r.authenticatedCollectorVerified,false);assert.equal(r.alertDeliveryVerified,false);assert.doesNotMatch(JSON.stringify(r),/private|aaaaaaaa|bbbbbbbb/);
});
test('a09 monitoring rejects wrong collector or worker identity and sequence replay',()=>{
 const c=createMonitoringEvidenceCollector(config());for(const k of ['collectorId','workerInstanceId'])assert.throws(()=>c.collect({...sample(),[k]:'c'.repeat(32)},now),/OBSERVATION_IDENTITY/);
 c.collect(sample(),now);assert.throws(()=>c.collect(sample(),now),/OBSERVATION_SEQUENCE/);
});
test('a09 monitoring rejects stale future or overlong collection windows',()=>{
 const c=createMonitoringEvidenceCollector(config());
 for(const changes of [{startedAtMs:now-101},{finishedAtMs:now+1},{startedAtMs:now+1}])assert.throws(()=>c.collect({...sample(),...changes},now),/OBSERVATION_WINDOW/);
 assert.throws(()=>c.collect(sample(),now+1001),/OBSERVATION_WINDOW/);
});
test('a09 monitoring repeated source timestamps cannot masquerade as new healthy samples',()=>{
 const c=createMonitoringEvidenceCollector(config());c.collect(sample(),now);
 const r=c.collect(sample(2),now);assert.equal(r.state,'unknown');assert.equal(r.queueObservationFresh,false);assert.equal(r.workerObservationFresh,false);
 assert.equal(c.collect(sample(3,now+1),now+1).transition,'recovered');
});
test('a09 monitoring fresh worker degradation and threshold recovery remain explicit',()=>{
 const c=createMonitoringEvidenceCollector(config()),s=sample();s.worker.families.financial='degraded';
 assert.equal(c.collect(s,now).state,'degraded');const next=sample(2,now+1);next.queue.families[0].dead='1';
 assert.equal(c.collect(next,now+1).state,'degraded');assert.equal(c.collect(sample(3,now+2),now+2).transition,'recovered');
});
test('a09 monitoring missing fresh worker cannot be masked by fresh queue',()=>{
 const c=createMonitoringEvidenceCollector(config()),s=sample();s.workerObservedAtMs=now-11;
 const r=c.collect(s,now);assert.equal(r.queueObservationFresh,true);assert.equal(r.workerObservationFresh,false);assert.equal(r.state,'unknown');
});

import {generateKeyPairSync,createHash,sign} from 'node:crypto';
import {createAuthenticatedMonitoringSupervisor} from '../scripts/a09-monitoring-supervision.mjs';
const canonical=v=>Array.isArray(v)?v.map(canonical):v!==null&&typeof v==='object'?Object.fromEntries(Object.keys(v).sort().map(k=>[k,canonical(v[k])])):v;
function signer(){
 const {publicKey,privateKey}=generateKeyPairSync('ed25519');
 return {privateKey,anchor:{signerId:'collector',publicKeyPem:publicKey.export({type:'spki',format:'pem'}),spkiSha256:createHash('sha256').update(publicKey.export({type:'spki',format:'der'})).digest('hex')}};
}
function signed(who,record){
 const payload=Buffer.from(JSON.stringify(canonical({format:'shehnat-a09-signed-evidence-v1',kind:'monitoring-observation',signerId:who.anchor.signerId,record})));
 return {payload:payload.toString('base64url'),signature:sign(null,payload,who.privateKey).toString('base64url')};
}
function supervisor(){
 const who=signer();return {who,s:createAuthenticatedMonitoringSupervisor({collectorConfig:config(),anchor:who.anchor,maxSilenceMs:100,startedAtMs:now})};
}
test('a09 authenticated monitoring binds signed observations and sanitizes output',()=>{
 const {who,s}=supervisor(),r=sample();r.worker.error='private-token';
 const e=s.observe(r,signed(who,r),now);assert.equal(e.state,'healthy');assert.equal(e.authenticatedCollectorVerified,true);assert.equal(e.actualWorkerSupervisionVerified,false);assert.doesNotMatch(JSON.stringify(e),/private|aaaaaaaa|bbbbbbbb/);
});
test('a09 authenticated monitoring rejects forged and modified observations without advancing sequence',()=>{
 const {who,s}=supervisor(),r=sample(),env=signed(who,r);
 assert.throws(()=>s.observe(r,signed(signer(),r),now),/SIGNATURE/);
 assert.throws(()=>s.observe({...r,sequence:2},env,now),/SIGNED_BINDING/);
 assert.equal(s.observe(r,env,now).state,'healthy');assert.throws(()=>s.observe(r,env,now),/OBSERVATION_SEQUENCE/);
});
test('a09 monitoring lifecycle starts unknown and expires at silence boundary',()=>{
 const {who,s}=supervisor();assert.equal(s.poll(now).reason,'starting');assert.equal(s.poll(now+100).reason,'observation_timeout');
 const r=sample(1,now+101);assert.equal(s.observe(r,signed(who,r),now+101).transition,'recovered');
 assert.equal(s.poll(now+200).state,'healthy');assert.equal(s.poll(now+201).state,'unknown');
});
test('a09 repeated source timestamps cannot extend supervision deadline',()=>{
 const {who,s}=supervisor(),r=sample();s.observe(r,signed(who,r),now);
 const repeat=sample(2);assert.equal(s.observe(repeat,signed(who,repeat),now+50).state,'unknown');
 assert.equal(s.poll(now+100).reason,'observation_timeout');
});
test('a09 signed worker degradation and recovery remain distinct',()=>{
 const {who,s}=supervisor(),r=sample();r.worker.families.financial='degraded';
 assert.equal(s.observe(r,signed(who,r),now).transition,'degraded');
 const next=sample(2,now+1);assert.equal(s.observe(next,signed(who,next),now+1).transition,'recovered');
 assert.throws(()=>s.poll(now),/SUPERVISION_CLOCK/);
});

const entry=(who,overrides={})=>({anchor:who.anchor,kinds:['monitoring-observation'],validFromMs:now-10,validUntilMs:now+1000,revokedAtMs:null,...overrides});
const lifecycleSupervisor=(who,trustEntries)=>createAuthenticatedMonitoringSupervisor({collectorConfig:config(),anchor:who.anchor,trustEntries,maxSilenceMs:100,startedAtMs:now});
test('a09 supervision accepts rotated lifecycle key and rejects expired key without fallback',()=>{
 const old=signer(),next=signer(),s=lifecycleSupervisor(old,[entry(old,{validUntilMs:now+1}),entry(next)]);
 const r=sample();assert.equal(s.observe(r,signed(old,r),now,old.anchor.spkiSha256).configuredKeyLifecycleVerified,true);
 const n=sample(2,now+1);assert.throws(()=>s.observe(n,signed(old,n),now+1,old.anchor.spkiSha256),/TRUST_EXPIRED/);
 assert.equal(s.observe(n,signed(next,n),now+1,next.anchor.spkiSha256).state,'healthy');
});
test('a09 supervision rejects revoked wrong-purpose and unknown lifecycle keys without consuming sequence',()=>{
 const who=signer(),other=signer(),r=sample();
 for(const [entries,fingerprint,error] of [[[entry(who,{revokedAtMs:now})],who.anchor.spkiSha256,/TRUST_REVOKED/],[[entry(who,{kinds:['audit']})],who.anchor.spkiSha256,/TRUST_PURPOSE/],[[entry(who)],other.anchor.spkiSha256,/TRUST_UNKNOWN_KEY/]]){
  const s=lifecycleSupervisor(who,entries);assert.throws(()=>s.observe(r,signed(who,r),now,fingerprint),error);assert.equal(s.poll(now).state,'unknown');
 }
 const s=lifecycleSupervisor(who,[entry(who)]);assert.throws(()=>s.observe(r,signed(who,r),now),/TRUST_UNKNOWN_KEY/);
 assert.equal(s.observe(r,signed(who,r),now,who.anchor.spkiSha256).state,'healthy');
});
test('a09 supervision rejects explicit malformed lifecycle and preserves legacy pin mode',()=>{
 const who=signer();for(const malformed of [undefined,null,[],{}])assert.throws(()=>lifecycleSupervisor(who,malformed),/TRUST_ENTRIES/);
 const legacy=supervisor(),r=sample();assert.equal(legacy.s.observe(r,signed(legacy.who,r),now).configuredKeyLifecycleVerified,false);
});
