import test from 'node:test';
import assert from 'node:assert/strict';
import {classify,evidence,requireResults,APPS,successfulJob} from './native-acceptance.mjs';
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


import {iterationPlan,requirePlatformGate,BUILD_PLATFORMS} from './native-acceptance.mjs';
const draftPlan={app:'investor',event:'pull_request',draft:true,cumulative:[c('production/investor/lib/dashboard.dart')],iteration:[c('production/investor/lib/dashboard.dart')],ordinal:1,synchronized:true};
test('ordinary draft iterations select exactly one platform in deterministic rotation',()=>{
  for(const app of Object.keys(APPS)) for(let ordinal=1;ordinal<=12;ordinal++){
    const changed=[c(APPS[app].root+'lib/dashboard.dart')];
    const result=iterationPlan({...draftPlan,app,ordinal,cumulative:changed,iteration:changed});
    assert.deepEqual(result.selected,[BUILD_PLATFORMS[(ordinal-1)%3]]);
    assert.equal(result.deferred.length,2);assert.equal(result.validate,true);
  }
});
test('affected platform overrides rotation, previous cumulative edit does not',()=>{
  for(const p of BUILD_PLATFORMS){
    const changes=[c('production/investor/'+p+'/file')];
    assert.deepEqual(iterationPlan({...draftPlan,cumulative:changes,iteration:changes}).selected,[p]);
  }
  assert.deepEqual(iterationPlan({...draftPlan,cumulative:[...draftPlan.cumulative,c('production/investor/ios/file')],ordinal:2}).selected,['android']);
});
test('sensitive dependency, plugin, security and multi-platform changes run all',()=>{
  for(const changes of [[c('production/investor/pubspec.lock')],[c('production/investor/lib/session/token.dart')],
    [c('production/investor/lib/dashboard.dart','+import "dart:io";')],[c('production/investor/web/index.html'),c('production/investor/ios/file')],
    [c('.github/workflows/production-investor.yml')]]){
    assert.deepEqual(iterationPlan({...draftPlan,cumulative:changes,iteration:changes}).selected,BUILD_PLATFORMS);
  }
});
test('ready PR requires synchronized full exact-head acceptance; main and dispatch full',()=>{
  assert.deepEqual(iterationPlan({...draftPlan,draft:false}).selected,BUILD_PLATFORMS);
  assert.throws(()=>iterationPlan({...draftPlan,draft:false,synchronized:false}));
  for(const event of ['push','workflow_dispatch']) assert.equal(iterationPlan({...draftPlan,event}).mode,'final');
  assert.equal(iterationPlan({...draftPlan,cumulative:[c('production/admin/src/a.ts')],iteration:[]}).mode,'not_applicable');
  assert.equal(iterationPlan({...draftPlan,cumulative:[c('production/backend/src/wallet.ts')],iteration:[]}).validate,true);
});
test('required final gate rejects deferred, failed, skipped, cancelled or invalid builds',()=>{
  const valid={mode:'final',validate:true,expected:{web:true,android:true,ios:true},actual:{web:'success',android:'success',ios:'success',validation:'success'},finalHeadSynchronized:true};
  assert.doesNotThrow(()=>requirePlatformGate(valid));
  for(const result of ['skipped','failure','cancelled','']) assert.throws(()=>requirePlatformGate({...valid,actual:{...valid.actual,ios:result}}));
  assert.throws(()=>requirePlatformGate({...valid,mode:'iteration',expected:{web:true,android:false,ios:false},actual:{web:'success',android:'skipped',ios:'skipped'}}));
  assert.throws(()=>requirePlatformGate({...valid,mode:'sensitive'}));
  assert.throws(()=>requirePlatformGate({...valid,finalHeadSynchronized:false}));
  assert.doesNotThrow(()=>requirePlatformGate({mode:'not_applicable',validate:false,expected:{web:false,android:false,ios:false},actual:{web:'skipped',validation:'skipped'},finalHeadSynchronized:false}));
});


test('owner-directed PR 131 draft native deferral preserves final acceptance and other PRs',()=>{
 const exception={prNumber:131,headRef:'feat/backend-batch4-financial-completion'};
 for(const app of Object.keys(APPS)){
  const changed=[c('production/backend/src/settlement.ts'),c('.github/scripts/native-acceptance.mjs')];
  const ctx={...draftPlan,app,cumulative:changed,iteration:changed,ordinal:2};
  const result=iterationPlan({...ctx,...exception});
  assert.deepEqual(result,{mode:'iteration',selected:['web'],deferred:['android','ios'],validate:true});
  assert.deepEqual(iterationPlan({...ctx,...exception,draft:false}).selected,BUILD_PLATFORMS);
  for(const event of ['push','workflow_dispatch'])assert.deepEqual(iterationPlan({...ctx,...exception,event}).selected,BUILD_PLATFORMS);
  assert.deepEqual(iterationPlan({...ctx,...exception,prNumber:135}).selected,BUILD_PLATFORMS);
  assert.deepEqual(iterationPlan({...ctx,...exception,headRef:'other'}).selected,BUILD_PLATFORMS);
 }
 const unaffected=iterationPlan({...draftPlan,...exception,app:'deal_broker',cumulative:[c('database/183.sql')],iteration:[c('database/183.sql')]});
 assert.equal(unaffected.mode,'not_applicable');
 assert.throws(()=>requirePlatformGate({mode:'iteration',validate:true,expected:{web:true,android:false,ios:false},actual:{web:'success',android:'skipped',ios:'skipped',validation:'success'},finalHeadSynchronized:true}),/DEFERRED/);
});

test('owner PR 139 draft exception selects only Web and preserves validation',()=>{
  for(const app of Object.keys(APPS)) for(const ordinal of [1,2,3]) {
    const changed=[c(APPS[app].root+'lib/dashboard.dart'),c('.github/scripts/native-acceptance.mjs')];
    const result=iterationPlan({...draftPlan,app,prNumber:139,ordinal,cumulative:changed,iteration:changed});
    assert.deepEqual(result,{mode:'iteration',selected:['web'],deferred:['android','ios'],validate:true});
    assert.deepEqual(iterationPlan({...draftPlan,app,prNumber:138,ordinal,cumulative:changed,iteration:changed}).selected,BUILD_PLATFORMS);
    assert.deepEqual(iterationPlan({...draftPlan,app,prNumber:139,draft:false,cumulative:changed,iteration:changed}).selected,BUILD_PLATFORMS);
    for(const event of ['push','workflow_dispatch']) assert.deepEqual(iterationPlan({...draftPlan,app,prNumber:139,event,cumulative:changed,iteration:changed}).selected,BUILD_PLATFORMS);
    assert.throws(()=>iterationPlan({...draftPlan,app,prNumber:139,draft:false,synchronized:false,cumulative:changed,iteration:changed}));
  }
  assert.equal(iterationPlan({...draftPlan,prNumber:139,cumulative:[c('production/admin/src/a.ts')],iteration:[]}).mode,'not_applicable');
  assert.throws(()=>requirePlatformGate({mode:'iteration',validate:true,expected:{web:true,android:false,ios:false},actual:{web:'success',android:'skipped',ios:'skipped',validation:'success'},finalHeadSynchronized:true}),/DEFERRED/);
});
