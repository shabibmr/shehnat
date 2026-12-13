import {expect,it} from 'vitest';
import type {TreasuryDetail,TreasuryRequest} from '../api/treasury';
import {makeTreasuryIntent,observedTreasuryOutcome,restoreTreasuryIntent} from './treasuryRecovery';
const id=(n:number)=>'01900000-0000-7000-8000-'+String(n).padStart(12,'0');
const actor=id(1),request=id(2),listing=id(3),approval=id(4),journal=id(5),contribution=id(6);
const row:TreasuryRequest={id:request,listing_id:listing,listing_version_id:id(7),request_type:'overdue_fill',amount_cents:'9007199254740993',reason:'fund',requested_by:id(8),status:'approved',approval_request_id:approval,created_at:'2026-12-13T00:00:00Z',overrun_request_id:null,approval_version:3,current_step_id:id(9),assigned_to:null};
const detail:TreasuryDetail={id:request,listingId:listing,status:'approved',approvalStatus:'approved',version:3,amountCents:row.amount_cents,remainingCents:row.amount_cents,treasuryBalanceCents:row.amount_cents,amountStillMatches:true,hasSufficientBalance:true,executionEnabled:true,contributionId:null,journalId:null,history:[],hasMore:false,canCancel:true};
it('reconciles an observed posted request without a second mutation',()=>{
 const i=makeTreasuryIntent(row,detail,actor,'execute','');
 const r={...row,status:'executed'},d={...detail,status:'executed',contributionId:contribution,journalId:journal};
 expect(observedTreasuryOutcome(i,r,d)).toBe(true);
 for(const x of [{amountCents:'9007199254740992'},{journalId:null},{version:4},{listingId:id(10)}])expect(observedTreasuryOutcome(i,r,{...d,...x})).toBe(false);
 expect(observedTreasuryOutcome(i,row,detail)).toBe(false);
 expect(observedTreasuryOutcome(i,{...r,approval_request_id:id(10)},d)).toBe(false);
});
it('requires terminal cancellation with retained approval version and no posting',()=>{
 const i=makeTreasuryIntent(row,detail,actor,'cancel','cancel reason');
 expect(observedTreasuryOutcome(i,{...row,status:'cancelled'},{...detail,status:'cancelled'})).toBe(true);
 expect(observedTreasuryOutcome(i,{...row,status:'cancelled'},{...detail,status:'cancelled',journalId:journal})).toBe(false);
});
it('requires new matching independent review history and exact next version',()=>{
 const r={...row,status:'proposed',assigned_to:actor},d={...detail,status:'proposed',approvalStatus:'pending'};
 const prior={id:id(11),actor_id:actor,action:'approve',assignee_id:null,reason:'review',created_at:'2026-12-13T00:00:00Z'};
 const i=makeTreasuryIntent(r,{...d,history:[prior]},actor,'approve','review');
 const after={...row,approval_version:4},next={...detail,version:4,history:[prior]};
 expect(observedTreasuryOutcome(i,after,next)).toBe(false);
 expect(observedTreasuryOutcome(i,after,{...next,history:[{...prior,id:id(12)}]})).toBe(true);
 expect(observedTreasuryOutcome(i,after,{...next,history:[{...prior,id:id(12),actor_id:id(8)}]})).toBe(false);
 expect(observedTreasuryOutcome(i,after,{...next,history:[{...prior,id:id(12),reason:'other'}]})).toBe(false);
});
it('fails closed on corrupt or cross-session persisted intents',()=>{
 const i=makeTreasuryIntent(row,detail,actor,'execute','');
 const storage=(owner:string,value:string|null)=>({getItem:(key:string)=>key==='shehnat.admin.draftOwner'?owner:value});
 expect(restoreTreasuryIntent(storage(actor,JSON.stringify(i)),'key',actor,request)).toEqual({intent:i,invalid:false});
 expect(restoreTreasuryIntent(storage(id(8),JSON.stringify(i)),'key',actor,request).invalid).toBe(true);
 expect(restoreTreasuryIntent(storage(actor,'{'),'key',actor,request).invalid).toBe(true);
 expect(restoreTreasuryIntent(storage(actor,JSON.stringify({...i,id:id(99)})),'key',actor,request).invalid).toBe(true);
});
