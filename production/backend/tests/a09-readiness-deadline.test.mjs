import {test} from 'node:test';
import assert from 'node:assert/strict';
import {setTimeout as delay} from 'node:timers/promises';
import {createReadinessProbe} from '../dist/readiness-probe.js';
test('an expired shared query cannot revive readiness, even for a later caller',async()=>{
 let calls=0,finish;
 const p=createReadinessProbe({query(){calls++;return calls===1?new Promise(resolve=>{finish=resolve}):Promise.resolve({rows:[{ok:1}]})}},{deadlineMs:100,cacheMs:0});
 const first=p.check();
 await delay(140);
 assert.equal(await first,false);
 const joined=p.check();
 finish({rows:[{ok:1}]});
 assert.equal(await joined,false);
 await delay(0);
 assert.equal(await p.check(),true);
 assert.equal(calls,2);
 assert.equal(p.snapshot().timeouts,2);
});
test('late success is cached only as unhealthy and validated options cannot be mutated',async()=>{
 let finish,calls=0;
 const options={deadlineMs:100,cacheMs:1000};
 const p=createReadinessProbe({query(){calls++;return new Promise(resolve=>{finish=resolve})}},options);
 const first=p.check();options.deadlineMs=10000;options.cacheMs=0;
 await delay(140);assert.equal(await first,false);
 finish({rows:[{ok:1}]});await delay(0);
 assert.equal(await p.check(),false);assert.equal(calls,1);
 assert.equal(p.snapshot().cacheHits,1);
});
