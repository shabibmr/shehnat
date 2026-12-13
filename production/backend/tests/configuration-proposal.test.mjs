import test from 'node:test';
import assert from 'node:assert/strict';
import {prepareConfigurationProposal as propose, prepareConfigurationReview as review} from '../dist/configuration-proposal.js';
const maker='aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', checker='bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
const base={id:'cccccccc-cccc-4ccc-8ccc-cccccccccccc',code:'listing_settlement',revision:2,calculationVersion:'v1.1',status:'approved',settings:{shareholderShareBps:7500,waiverStandInMillionths:200000,depositTimeoutDays:14}};
const proposalId='dddddddd-dddd-4ddd-8ddd-dddddddddddd';
const command=(changes={shareholderShareBps:7501})=>({baseId:base.id,baseRevision:base.revision,changes,reason:'Review configuration update'});
const pending={id:proposalId,revision:3,status:'pending',base,proposerId:maker};
const decision={proposalId,proposalRevision:3,decision:'approve',reason:'Independently examined'};
test('exact comparison, derived reserve complement and untouched original',()=>{
 const p=propose(base,maker,command({shareholderShareBps:7501,waiverStandInMillionths:200001}));
 assert.deepEqual(p.changes,[{key:'shareholderShareBps',before:7500,after:7501},{key:'waiverStandInMillionths',before:200000,after:200001}]);
 assert.equal(p.reserveShareBpsBefore,2500);assert.equal(p.reserveShareBpsAfter,2499);assert.equal(p.proposed.depositTimeoutDays,14);
 assert.equal(base.settings.shareholderShareBps,7500);assert.equal(p.executionAuthority,false);
 assert.throws(()=>{p.proposed.shareholderShareBps=0},TypeError);
});
test('whole-day and exact boundary values accepted',()=>{
 const p=propose(base,maker,command({shareholderShareBps:10000,waiverStandInMillionths:1,depositTimeoutDays:1}));assert.equal(p.reserveShareBpsAfter,0);
});
test('reject fractional, coerced, unsafe or out-of-range numeric values',()=>{
 for(const v of [1.2,'7500',NaN,Infinity,-1,10001,Number.MAX_SAFE_INTEGER+1])assert.throws(()=>propose(base,maker,command({shareholderShareBps:v})),/invalid proposal value/);
 for(const v of [0,1000001,1.2])assert.throws(()=>propose(base,maker,command({waiverStandInMillionths:v})),/invalid proposal value/);
 for(const v of [0,2147483648,1.2])assert.throws(()=>propose(base,maker,command({depositTimeoutDays:v})),/invalid proposal value/);
});
test('no arbitrary fee, rounding, reserve or manager policy changes',()=>{
 for(const changes of [{reserveShareBps:2000},{feeBps:100},{rounding:'floor'},{managerContribution:20},JSON.parse('{"__proto__":{}}')])assert.throws(()=>propose(base,maker,command(changes)),/invalid proposal fields/);
});
test('reject empty/no-op changes and missing reason',()=>{
 assert.throws(()=>propose(base,maker,command({})),/must change/);assert.throws(()=>propose(base,maker,command({shareholderShareBps:7500})),/must change/);
 assert.throws(()=>propose(base,maker,{...command(),reason:'  '}),/invalid proposal text/);
});
test('reject stale, invalid or non-approved base',()=>{
 assert.throws(()=>propose(base,maker,{...command(),baseRevision:1}),/stale proposal baseline/);
 assert.throws(()=>propose({...base,status:'draft'},maker,command()),/approved baseline/);
 assert.throws(()=>propose({...base,settings:{...base.settings,shareholderShareBps:'7500'}},maker,command()),/invalid proposal value/);
 assert.throws(()=>propose(base,'bad',command()),/invalid proposal identity/);
});
test('review binds exact proposal revision and baseline without granting authority',()=>{
 const result=review(pending,base,checker,decision);assert.equal(result.proposalRevision,3);assert.equal(result.reviewerId,checker);assert.equal(result.executionAuthority,false);
 for(const d of ['return','reject'])assert.equal(review(pending,base,checker,{...decision,decision:d}).decision,d);
});
test('reject self-review including case variants, stale revision and terminal state',()=>{
 assert.throws(()=>review(pending,base,maker.toUpperCase(),decision),/maker cannot review/);
 assert.throws(()=>review(pending,base,checker,{...decision,proposalRevision:2}),/stale proposal review/);
 assert.throws(()=>review({...pending,status:'approved'},base,checker,decision),/stale proposal review/);
});
test('reject changed current rule identity, settings and calculation version',()=>{
 for(const changed of [{...base,id:proposalId},{...base,revision:3},{...base,calculationVersion:'other'},{...base,settings:{...base.settings,depositTimeoutDays:15}}])assert.throws(()=>review(pending,changed,checker,decision),/stale proposal baseline/);
});
test('reject missing decision reasons and attempts to assert authority',()=>{
 assert.throws(()=>review(pending,base,checker,{...decision,reason:''}),/invalid proposal text/);
 assert.throws(()=>review(pending,base,checker,{...decision,executionAuthority:true}),/invalid proposal fields/);
 assert.throws(()=>review(pending,base,checker,{...decision,decision:'publish'}),/invalid proposal decision/);
});
