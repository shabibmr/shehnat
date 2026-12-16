import {expect,it} from 'vitest';
import {executedExpenseEvidence} from './expenseApproval';
import type {ExpenseList,OverrunSummary,OverrunItem} from './overrun';
const id=(n:number)=>'01900000-0000-7000-8000-'+String(n).padStart(12,'0');
const listing=id(1),shipment=id(2),expenseId=id(3);
const expense:ExpenseList['items'][number]={id:expenseId,expense_kind:'unplanned',description:'Extra cost',status:'approved',version:2,planned_amount_cents:'0',actual_amount_cents:'1234',paid_cents:null,ledger_transaction_id:null,created_at:'2026-12-12T00:00:00Z'};
const item:OverrunItem={id:id(4),expense_id:expenseId,shipment_id:shipment,version:3,status:'executed',amount_cents:'1234',budget_excess_cents:'1234',proceeds_cents:'0',shortfall_cents:'1234',reason:'funding',decision_reason:null,evidence_version_id:id(5),created_at:'2026-12-12T00:00:00Z',contribution_id:id(6),journal_id:id(7),can_decide:false};
const summary:OverrunSummary={listingId:listing,originalTargetCents:'10000',initialCapitalCents:'10000',overrunCapitalCents:'1234',totalNetCapitalCents:'11234',expectedEscrowCents:'11234',actualEscrowCents:'11234',reconciliationStatus:'matched',executionEnabled:false,hasMore:false,items:[item]};
it('recognizes actual atomic overrun approval without offering a second decision',()=>{
 expect(executedExpenseEvidence(listing,shipment,expense,summary)).toEqual(item);
 expect(executedExpenseEvidence(listing,shipment,{...expense,status:'proposed'},summary)).toBeNull();
 expect(executedExpenseEvidence(listing,id(8),expense,summary)).toBeNull();
 expect(executedExpenseEvidence(listing,shipment,expense,{...summary,items:[{...item,amount_cents:'1233'}]})).toBeNull();
});
