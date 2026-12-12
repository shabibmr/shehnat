import {afterEach,expect,it,vi} from 'vitest';
import {approvalEvidence,approvalFingerprint,approveExpense} from './expenseApproval';
import type {ExpenseList,OverrunSummary,OverrunItem} from './overrun';
const id=(n:number)=>'01900000-0000-7000-8000-'+String(n).padStart(12,'0');
const listing=id(1),shipment=id(2),expenseId=id(3);
const expense:ExpenseList['items'][number]={id:expenseId,expense_kind:'unplanned',description:'Extra cost',status:'proposed',version:1,planned_amount_cents:'0',actual_amount_cents:'1234',paid_cents:null,ledger_transaction_id:null,created_at:'2026-12-12T00:00:00Z'};
const item:OverrunItem={id:id(4),expense_id:expenseId,shipment_id:shipment,version:3,status:'executed',amount_cents:'1234',budget_excess_cents:'1234',proceeds_cents:'0',shortfall_cents:'1234',reason:'funding',decision_reason:null,evidence_version_id:id(5),created_at:'2026-12-12T00:00:00Z',contribution_id:id(6),journal_id:id(7),can_decide:false};
const summary:OverrunSummary={listingId:listing,originalTargetCents:'10000',initialCapitalCents:'10000',overrunCapitalCents:'1234',totalNetCapitalCents:'11234',expectedEscrowCents:'11234',actualEscrowCents:'11234',reconciliationStatus:'matched',executionEnabled:true,hasMore:false,items:[item]};
afterEach(()=>vi.unstubAllGlobals());
it('requires matching executed overrun, exact amounts, reconciliation, gate and finance permission',()=>{
 expect(approvalEvidence(listing,shipment,expense,summary,true)).toEqual(item);
 for(const s of [{...summary,executionEnabled:false},{...summary,reconciliationStatus:'mismatch'},{...summary,items:[{...item,status:'approved'}]},{...summary,items:[{...item,journal_id:null}]},{...summary,items:[{...item,budget_excess_cents:'1233'}]},{...summary,items:[{...item,shipment_id:id(8)}]},{...summary,items:[item,{...item,id:id(8),status:'proposed'}]}])expect(approvalEvidence(listing,shipment,expense,s,true)).toBeNull();
 expect(approvalEvidence(listing,shipment,expense,summary,false)).toBeNull();expect(approvalEvidence(listing,shipment,{...expense,status:'approved'},summary,true)).toBeNull();
 expect(approvalFingerprint(expense,item)).not.toEqual(approvalFingerprint({...expense,version:2},item));
});
it('uses only versioned approval, never payment, and validates nonfinancial receipt',async()=>{
 const f=vi.fn(async()=>Response.json({id:expenseId,version:2,status:'approved',journalId:null,replayed:false}));vi.stubGlobal('fetch',f);
 await expect(approveExpense(expenseId,1,'Reviewed funding')).resolves.toMatchObject({status:'approved'});
 expect(f).toHaveBeenCalledWith(`/api/v1/staff/expenses/${expenseId}/decision`,expect.objectContaining({method:'POST',body:JSON.stringify({action:'approve',version:1,reason:'Reviewed funding'})}));
 f.mockImplementation(async()=>Response.json({id:expenseId,version:2,status:'approved',journalId:id(9),replayed:false}));
 await expect(approveExpense(expenseId,1,'Reviewed funding')).rejects.toThrow();
});
