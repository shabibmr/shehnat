import {test} from 'node:test';import assert from 'node:assert/strict';import {createWorkerTelemetry} from '../dist/worker-telemetry.js';
test('local status telemetry has fixed keys and never exposes unknown labels',()=>{const t=createWorkerTelemetry();t.reportLocal('domain_published');t.reportLocal('domain_published');t.reportLocal('registration_delivered');t.reportLocal('sensitive arbitrary value');const s=t.snapshot();assert.equal(s.local.domain_published,2);assert.equal(s.local.registration_delivered,1);assert.equal(s.unknownReports,1);assert.equal(Object.hasOwn(s.local,'sensitive arbitrary value'),false);s.local.domain_published=99;assert.equal(t.snapshot().local.domain_published,2)});

test('health distinguishes startup, progress, stale activity and errors without raw labels',async()=>{let clock=0;const t=createWorkerTelemetry(()=>clock);assert.equal(t.health(100).state,'starting');clock=101;assert.equal(t.health(100).state,'stale');t.reportLocal('domain_idle');assert.equal(t.health(100).state,'active');clock=150;t.reportLocal('domain_failed');assert.equal(t.health(100).state,'degraded');assert.equal(t.health(100).consecutiveErrors,1);clock=151;t.reportRegistration('published');assert.equal(t.health(100).state,'active');clock=252;assert.equal(t.health(100).state,'stale');t.reportLocal('unknown secret');assert.equal(t.health(100).state,'stale');assert.throws(()=>t.health(0),/threshold/)});
test('failed batches update sanitized health and never retain error messages',async()=>{let clock=0;const t=createWorkerTelemetry(()=>clock);await assert.rejects(t.observeBatch(async()=>{clock=1;throw Error('secret')}));assert.equal(t.health(10).state,'degraded');assert.equal(t.health(10).inFlight,0);assert.ok(!JSON.stringify(t.health(10)).includes('secret'))});

test('healthy unrelated stages cannot hide domain or financial delivery failures',()=>{let now=0;const t=createWorkerTelemetry(()=>now);assert.equal(t.familyHealth(10).domain.state,'unobserved');t.reportLocal('domain_failed');t.reportLocal('financial_lease_lost');now=1;t.reportLocal('registration_idle');assert.equal(t.familyHealth(10).domain.state,'degraded');assert.equal(t.familyHealth(10).financial.state,'degraded');assert.equal(t.familyHealth(10).registration.state,'active');t.reportLocal('domain_published');assert.equal(t.familyHealth(10).domain.state,'active');assert.equal(t.familyHealth(10).financial.state,'degraded');now=12;assert.equal(t.familyHealth(10).domain.state,'stale')});

test('disposable service health requires all polling families, excludes unused batch and cannot mask a failed family',()=>{
 let clock=0;const t=createWorkerTelemetry(()=>clock);
 assert.equal(t.localServiceHealth(100).state,'starting');
 for(const status of ['registration_idle','local_idle','financial_idle','domain_idle','queue_sampled'])t.reportLocal(status);
 assert.equal(t.localServiceHealth(100).state,'active');assert.equal(Object.hasOwn(t.localServiceHealth(100).families,'batch'),false);
 clock=1;t.reportLocal('financial_failed');t.reportLocal('registration_idle');
 assert.equal(t.localServiceHealth(100).state,'degraded');
 t.reportLocal('financial_idle');assert.equal(t.localServiceHealth(100).state,'active');
 clock=102;t.reportLocal('registration_idle');assert.equal(t.localServiceHealth(100).state,'stale');
 const fresh=createWorkerTelemetry(()=>clock);fresh.reportLocal('registration_idle');clock=203;fresh.reportLocal('registration_idle');assert.equal(fresh.localServiceHealth(100).state,'stale');
});
