import {uuid,type ExpenseList,type OverrunSummary} from './overrun';
type Expense=ExpenseList['items'][number];
export function executedExpenseEvidence(listingId:string,shipmentId:string,expense:Expense,summary:OverrunSummary){
 if(!uuid(listingId)||!uuid(shipmentId)||summary.listingId!==listingId||expense.expense_kind!=='unplanned'||!['approved','closed'].includes(expense.status)||typeof expense.actual_amount_cents!=='string'||!/^\d+$/.test(expense.actual_amount_cents))return null;
 const rows=summary.items.filter(r=>r.expense_id===expense.id&&r.shipment_id===shipmentId&&r.status==='executed'&&r.amount_cents===expense.actual_amount_cents&&r.budget_excess_cents===expense.actual_amount_cents);
 return rows.length===1?rows[0]!:null;
}
