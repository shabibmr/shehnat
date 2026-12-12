import {useRef,useState} from 'react';
import {captureApiSession} from '../api/client';
import {approvalEvidence,approvalFingerprint,approveExpense} from '../api/expenseApproval';
import {overrun,type ExpenseList,type OverrunSummary} from '../api/overrun';
import {draftKey,isDraftOwner} from '../lib/draftStorage';
import {usd} from '../lib/format';
import {Card,ErrorNote} from './ui';
type Expense=ExpenseList['items'][number];
export function IndependentExpenseApproval({listingId,shipmentId,expense,summary,offset,finance,owner,refreshing,onDone}:{listingId:string;shipmentId:string;expense:Expense;summary:OverrunSummary;offset:number;finance:boolean;owner:string;refreshing:boolean;onDone:()=>void}){
 const item=approvalEvidence(listingId,shipmentId,expense,summary,finance);
 const [reason,setReason]=useState(''),[confirmed,setConfirmed]=useState<string|null>(null),[busy,setBusy]=useState(false),[error,setError]=useState<unknown>(null),[receipt,setReceipt]=useState<string|null>(null);
 const storageKey=draftKey(owner,'expense-approval:'+expense.id+':'+expense.version);
 const [unresolved,setUnresolved]=useState(()=>{try{return !isDraftOwner(sessionStorage,owner)||sessionStorage.getItem(storageKey)!==null;}catch{return true;}});
 const lock=useRef(false);
 const fingerprint=item?approvalFingerprint(expense,item):null;
 const confirmation=JSON.stringify([owner,listingId,shipmentId,fingerprint,reason.trim()]);
 const valid=!!item&&!!reason.trim()&&reason.trim().length<=1000&&!refreshing&&!unresolved;
 async function submit(){
  if(lock.current||!valid||!item||confirmed!==confirmation||receipt!==null)return;
  lock.current=true;setBusy(true);setError(null);
  try{
   if(!isDraftOwner(sessionStorage,owner)||sessionStorage.getItem(storageKey)!==null)throw Error('Unresolved command or changed staff session');
   const ensure=captureApiSession();
   const [cap,freshExpenses,freshSummary]=await Promise.all([overrun.capabilities(),overrun.expenses(shipmentId),overrun.summary(listingId,offset)]);
   ensure();
   const fresh=freshExpenses.items.find(x=>x.id===expense.id),proof=approvalEvidence(listingId,shipmentId,fresh,freshSummary,cap.finance===true);
   if(!fresh||!proof||approvalFingerprint(fresh,proof)!==fingerprint)throw Error('Expense or funding evidence changed. Refresh and review again.');
   if(!isDraftOwner(sessionStorage,owner))throw Error('Staff session changed');
   sessionStorage.setItem(storageKey,JSON.stringify({listingId,shipmentId,expenseId:expense.id,version:expense.version,reason:reason.trim(),fingerprint}));
   setUnresolved(true);
   const result=await approveExpense(expense.id,expense.version,reason.trim());ensure();
   if(!isDraftOwner(sessionStorage,owner))throw Error('Staff session changed');
   sessionStorage.removeItem(storageKey);setUnresolved(false);setReceipt(result.id+' · version '+result.version);setConfirmed(null);
  }catch(e){setError(e);setConfirmed(null);}finally{lock.current=false;setBusy(false);onDone();}
 }
 if(!finance||expense.expense_kind!=='unplanned')return null;
 return <Card title="Independent unplanned expense approval">
 <p>Requires an executed overrun covering the exact unplanned amount, a matching listing and shipment, current expense version, and open server overrun gates. The server enforces independent finance authorization, clean evidence, budget and capital checks. Approval does not pay the expense.</p>
 {unresolved&&<p role="alert">An unresolved approval attempt exists for this expense version. Review the refreshed server status and audit evidence with an authorized operator. This panel will not retry or replace the original command automatically.</p>}
 {!item?<p>Eligible executed overrun evidence is not available on the selected page, or the expense is no longer proposed. No approval offered.</p>:<>
 <p>{expense.description} · {usd(expense.actual_amount_cents)} · Expense version {expense.version}</p>
 <p>Executed overrun {item.id} · Version {item.version} · Budget excess {usd(item.budget_excess_cents)} · Proceeds {usd(item.proceeds_cents)} · Treasury shortfall {usd(item.shortfall_cents)}</p>
 <p>Overrun evidence {item.evidence_version_id} · Contribution {item.contribution_id??'None'} · Journal {item.journal_id??'None'}</p>
 <p>The expense creator is not exposed by this read contract. The backend rejects self-approval; this interface does not infer independence.</p>
 <fieldset disabled={busy||refreshing||unresolved||receipt!==null}><legend>Approve expense only</legend>
 <label className="field"><span className="label">Audit reason</span><textarea maxLength={1000} value={reason} onChange={e=>{setReason(e.target.value);setConfirmed(null);}}/></label>
 <label className="checkbox"><input type="checkbox" checked={confirmed===confirmation} disabled={!valid} onChange={e=>setConfirmed(e.target.checked?confirmation:null)}/>I reviewed the executed overrun and current expense</label>
 <button type="button" className="btn btn-primary" disabled={!valid||confirmed!==confirmation} onClick={()=>void submit()}>Confirm expense approval</button></fieldset>
 </>}
 {error!==null&&<ErrorNote error={error}/>} {receipt&&<p role="status">Approved: {receipt}. No payment submitted.</p>}
 </Card>;
}
