import {executedExpenseEvidence} from '../api/expenseApproval';
import type {ExpenseList,OverrunSummary} from '../api/overrun';
import {Card,Status} from './ui';
import {usd} from '../lib/format';
export function ExecutedExpenseEvidence({listingId,shipmentId,expense,summary}:{listingId:string;shipmentId:string;expense:ExpenseList['items'][number];summary:OverrunSummary}){
 if(expense.expense_kind!=='unplanned')return null;
 const proof=executedExpenseEvidence(listingId,shipmentId,expense,summary);
 return <Card title="Independent overrun expense authorization"><p>The existing overrun maker-checker command atomically approves the expense on execution. A second approval is neither required nor available; no payment is submitted here.</p><p>{expense.description} · {usd(expense.actual_amount_cents)} · <Status value={expense.status}/> · Expense version {expense.version}</p>{proof?<p>Executed overrun {proof.id} · Evidence {proof.evidence_version_id} · Contribution {proof.contribution_id??'None'} · Journal {proof.journal_id??'None'}</p>:<p>No matching executed overrun and approved expense on this page.</p>}</Card>;
}
