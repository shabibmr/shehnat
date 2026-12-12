import test from 'node:test';
import assert from 'node:assert/strict';
import {classify,decide,evidence,requireResults,APPS,successfulJob} from './native-acceptance.mjs';
const c=(path,patch='')=>({path,patch});
test('shared ordinary Dart defers both; platform code and dependencies force both',()=>{
  for(const app of Object.keys(APPS)){
    const root=APPS[app].root;
    assert.deepEqual(classify(app,[c(root+'lib/features/dashboard.dart')]).immediate,{android:false,ios:false});
    assert.deepEqual(classify(app,[c(root+'lib/features/dashboard.dart')]).relevant,{android:true,ios:true});
    for(const path of [root+'pubspec.lock',root+'lib/main.dart',root+'lib/session/token.dart','production/packages/shehnat_ui/pubspec.yaml','.github/scripts/native-acceptance.mjs','unknown-build-tool.sh'])
      assert.deepEqual(classify(app,[c(path)]).immediate,{android:true,ios:true});
    assert.equal(classify(app,[c(root+'lib/features/dashboard.dart','+import "dart:io";')]).immediate.ios,true);
    assert.equal(classify(app,[c('production/packages/shehnat_ui/lib/src/card.dart')]).relevant.android,true);
  }
});
test('platform isolation, backend and documentation exclusions, test/web validation',()=>{
  for(const app of Object.keys(APPS)){
    const root=APPS[app].root;
    assert.deepEqual(classify(app,[c(root+'android/app/build.gradle.kts')]).immediate,{android:true,ios:false});
    assert.deepEqual(classify(app,[c(root+'ios/Runner/Info.plist')]).immediate,{android:false,ios:true});
    assert.equal(classify(app,[c('production/backend/src/a.ts'),c('database/123.sql'),c(root+'README.md')]).validate,false);
    assert.equal(classify(app,[c(root+'test/foo_test.dart'),c(root+'web/index.html')]).validate,true);
    assert.equal(classify(app,[c(root+'test/foo_test.dart')]).relevant.android,false);
  }
});
const base={event:'push',manual:true,candidate:{relevant:true,immediate:false},pending:{count:1,limit:5,oldest:0,immediate:false},checkpoint:{sha:'a'},failed:false,now:1000};
test('threshold, schedule, age, failures and significant changes override deferral',()=>{
  assert.equal(decide(base).state,'DEFERRED');
  for(const n of [5,10]) assert.equal(decide({...base,pending:{...base.pending,count:n,limit:n}}).run,true);
  assert.equal(decide({...base,event:'schedule'}).run,true);
  assert.equal(decide({...base,event:'schedule',pending:{...base.pending,count:0}}).run,false);
  assert.equal(decide({...base,now:86400000}).run,true);
  assert.equal(decide({...base,failed:true}).run,true);
  assert.equal(decide({...base,checkpoint:null}).run,true);
  assert.equal(decide({...base,event:'pull_request',candidate:{relevant:true,immediate:true}}).run,true);
  assert.equal(decide({...base,event:'pull_request',candidate:{relevant:false,immediate:false},failed:true}).run,false);
  assert.equal(decide({...base,event:'workflow_dispatch'}).run,true);
  assert.equal(decide({...base,event:'workflow_dispatch',manual:false}).run,false);
});
const run=(id,sha,event='push')=>({id,head_sha:sha,head_branch:'main',event,status:'completed'});
const job=(app,p,sha,conclusion='success')=>({name:p,id:p,head_sha:sha,status:'completed',conclusion,steps:[{name:APPS[app].steps[p],status:'completed',conclusion}]});
test('independent checkpoints, skip and PR cannot count, unresolved failure forces repair',async()=>{
 const a='investor', runs=[run(5,'e','pull_request'),run(4,'d','schedule'),run(3,'c'),run(2,'b'),run(1,'a')];
 const jobs={5:[job(a,'android','e'),job(a,'ios','e')],4:[job(a,'android','d','skipped'),job(a,'ios','d','failure')],3:[job(a,'android','c'),job(a,'ios','c','skipped')],2:[job(a,'ios','b')],1:[]};
 const e=await evidence(a,runs,async id=>jobs[id],()=>true);
 assert.equal(e.android.checkpoint.sha,'c');assert.equal(e.android.failed,false);
 assert.equal(e.ios.checkpoint.sha,'b');assert.equal(e.ios.failed,true);
 assert.equal(successfulJob(job(a,'android','c'),APPS[a].steps.android,'other'),false);
 assert.equal(successfulJob({...job(a,'android','c'),steps:[]},APPS[a].steps.android,'c'),false);
 const exact=await evidence(a,runs,async id=>jobs[id],s=>s==='d');
 assert.equal(exact.android.checkpoint,null);assert.equal(exact.ios.checkpoint,null);
});
test('aggregate gate rejects skipped required, failed and unexpected results',()=>{
 assert.doesNotThrow(()=>requireResults({android:true,ios:false},{android:'success',ios:'skipped'}));
 for(const value of ['failure','cancelled','skipped','']) assert.throws(()=>requireResults({android:true},{android:value}));
 assert.throws(()=>requireResults({ios:false},{ios:'success'}));
 assert.throws(()=>requireResults({ios:'true'},{ios:'success'}));
});

test('failed aggregate gate with skipped native jobs cannot silently defer a repair',async()=>{
 const a='deal_broker', runs=[run(2,'b'),run(1,'a')];
 const data={2:[job(a,'android','b','skipped'),job(a,'ios','b','skipped'),{name:APPS[a].gate,conclusion:'failure'}],1:[job(a,'android','a'),job(a,'ios','a')]};
 const e=await evidence(a,runs,async id=>data[id],()=>true);
 for(const p of ['android','ios']) {assert.equal(e[p].failed,true);assert.equal(e[p].checkpoint.sha,'a');}
});
test('historical unverified success is not fabricated as either a failure or a checkpoint',async()=>{
 const a='deal_broker';const e=await evidence(a,[run(1,'a')],async()=>[{name:'ios',head_sha:'a',status:'completed',conclusion:'success',steps:[]}],()=>true);
 assert.equal(e.ios.checkpoint,null);assert.equal(e.ios.failed,false);
});
