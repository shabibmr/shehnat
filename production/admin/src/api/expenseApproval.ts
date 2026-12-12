import {request} from './client';
import {uuid,type ExpenseList,type OverrunSummary,type OverrunItem} from './overrun';
import type {paths} from './schema';
type Expense=ExpenseList['items'][number];
type Decision=paths['/api/v1/staff/expenses/{id}/decision']['post'];
const positive=(s:unknown):s is string=>typeof s==='string'&&/^[1-9][0-9]{0,9}$/.test(s)&&BigInt(s)<=1000000000n;
const unsigned=(s:unknown):s is string=>typeof s==='string'&&/^\d+$/.test(s);
const version=(v:unknown):v is number=>typeof v==='number'&&Number.isSafeInteger(v)&&v>=1&&v<2147483647;
export function approvalEvidence(listingId:string,shipmentId:string,expense:Expense|undefined,summary:OverrunSummary|undefined,finance:boolean):OverrunItem|null{
 if(!finance||!uuid(listingId)||!uuid(shipmentId)||!expense||!uuid(expense.id)||expense.expense_kind!=='unplanned'||expense.status!=='proposed'||!version(expense.version)||!positive(expense.actual_amount_cents)||expense.planned_amount_cents!=='0'||!summary||summary.listingId!==listingId||summary.executionEnabled!==true||summary.reconciliationStatus!=='matched'||!Array.isArray(summary.items))return null;
 const relevant=summary.items.filter(r=>r.expense_id===expense.id);
 if(relevant.some(r=>r.status==='proposed'||r.status==='approved'))return null;
 const executed=relevant.filter(r=>r.status==='executed');
 if(executed.length!==1)return null;
 const item=executed[0]!;
 if(item.shipment_id!==shipmentId||!uuid(item.id)||!version(item.version)||!uuid(item.evidence_version_id)||item.amount_cents!==expense.actual_amount_cents||item.budget_excess_cents!==expense.actual_amount_cents||!unsigned(item.shortfall_cents)||!unsigned(item.proceeds_cents)||BigInt(item.shortfall_cents)>BigInt(item.amount_cents)||BigInt(item.proceeds_cents)>BigInt(item.amount_cents))return null;
 if(BigInt(item.shortfall_cents)>0n&&(!item.contribution_id||!uuid(item.contribution_id)||!item.journal_id||!uuid(item.journal_id)))return null;
 return item;
}
export function approvalFingerprint(expense:Expense,item:OverrunItem){
 return JSON.stringify([expense.id,expense.version,expense.description,expense.actual_amount_cents,item.id,item.version,item.shipment_id,item.amount_cents,item.budget_excess_cents,item.shortfall_cents,item.proceeds_cents,item.evidence_version_id,item.contribution_id,item.journal_id]);
}
export async function approveExpense(expenseId:string,expectedVersion:number,reason:string){
 if(!uuid(expenseId)||!version(expectedVersion)||reason!==reason.trim()||!reason||reason.length>1000)throw Error('Invalid expense approval');
 const body:Decision['requestBody']['content']['application/json']={action:'approve',version:expectedVersion,reason};
 const result=await request<Decision['responses'][200]['content']['application/json']>('POST',`/api/v1/staff/expenses/${expenseId}/decision`,body);
 if(result.id!==expenseId||result.version!==expectedVersion+1||result.status!=='approved'||result.journalId!==null||result.replayed!==false)throw Error('Unrecognized approval receipt; reconcile server state before any retry');
 return result;
}
