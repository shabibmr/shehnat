import {useRef,useState} from 'react';
import {draftKey,isDraftOwner} from '../lib/draftStorage';
import {makeTreasuryIntent,restoreTreasuryIntent,observedTreasuryOutcome,type TreasuryIntent} from '../lib/treasuryRecovery';
import {useMutation,useQueryClient} from '@tanstack/react-query';
import {useMe} from '../auth/auth';
import {treasury,type TreasuryDetail,type TreasuryRequest} from '../api/treasury';
import {treasuryActions,type TreasuryAction} from '../lib/treasuryPolicy';
import {captureApiSession} from '../api/client';
import {treasuryFingerprint} from '../lib/treasuryPolicy';
import {uniqueQueueRow} from '../lib/treasuryQueueRecovery';
import {ErrorNote} from './ui';
import {usd} from '../lib/format';
import {assertTreasuryActionReceipt,assertTreasuryExecutionReadback} from '../lib/treasuryEvidence';
const labels:Record<TreasuryAction,string>={assign:'Assign to me',unassign:'Unassign',approve:'Approve',reject:'Reject',return:'Return',execute:'Execute approved funding',cancel:'Cancel approved reservation'};
export function TreasuryRequestActions({row,detail,refreshing}:{row:TreasuryRequest;detail:TreasuryDetail;refreshing:boolean}){
 const me=useMe(),qc=useQueryClient(),[action,setAction]=useState<TreasuryAction|null>(null),[reason,setReason]=useState(''),[confirm,setConfirm]=useState<string|null>(null);
 const key=draftKey(me.id,'treasury-request:'+detail.id),[restored]=useState(()=>restoreTreasuryIntent(sessionStorage,key,me.id,detail.id)),[pending,setPending]=useState<TreasuryIntent|null>(restored.intent),[recovering,setRecovering]=useState(false),[recoveryError,setRecoveryError]=useState<unknown>(null),[observed,setObserved]=useState(false);
 const lock=useRef(false);
 const choices=treasuryActions(row,detail,me.id);
 const fingerprint=treasuryFingerprint(row,detail),confirmation=JSON.stringify([me.id,fingerprint,action,reason.trim()]);
 const valid=!pending&&!restored.invalid&&action!==null&&choices.includes(action)&&detail.version!==null&&reason.trim().length<=1000&&(!['reject','return','cancel'].includes(action)||!!reason.trim());
 const m=useMutation({mutationFn:async()=>{
  if(!valid||confirm!==confirmation||refreshing||!action||detail.version===null)throw Error('Refresh and confirm the current request.');
  if(!isDraftOwner(sessionStorage,me.id)||sessionStorage.getItem(key)!==null)throw Error('Unresolved Treasury command or changed session');
  const ensure=captureApiSession();const [list,fresh]=await Promise.all([treasury.requests(),treasury.detail(detail.id)]);ensure();const current=uniqueQueueRow(list.items,detail.id);
  if(!current||treasuryFingerprint(current,fresh)!==fingerprint||!treasuryActions(current,fresh,me.id).includes(action))throw Error('Treasury evidence changed. Review again.');
  if(!isDraftOwner(sessionStorage,me.id)||sessionStorage.getItem(key)!==null)throw Error('Unresolved Treasury command or changed session');
  const intent=makeTreasuryIntent(current,fresh,me.id,action,reason);
  sessionStorage.setItem(key,JSON.stringify(intent));setPending(intent);setObserved(false);
  const receipt=action==='execute'?await treasury.execute(detail.id):action==='cancel'?await treasury.cancel(detail.id,{version:detail.version,reason:reason.trim()}):await treasury.review(detail.id,{version:detail.version,action,...(action==='assign'?{assigneeId:me.id}:{}),...(reason.trim()?{reason:reason.trim()}:{})});
  ensure();assertTreasuryActionReceipt(action,detail.id,detail.version,me.id,receipt);
  if(action==='execute'){const posted=await treasury.detail(detail.id);ensure();assertTreasuryExecutionReadback(fresh,receipt,posted);}
  if(!isDraftOwner(sessionStorage,me.id)||sessionStorage.getItem(key)!==JSON.stringify(intent))throw Error('Staff session or saved intent changed');
  sessionStorage.removeItem(key);setPending(null);return receipt;
 },retry:false,onSuccess:()=>{setConfirm(null);setAction(null);setReason('');},onError:()=>setConfirm(null),onSettled:async()=>{try{await Promise.all([qc.invalidateQueries({queryKey:['treasury-detail',detail.id]}),qc.invalidateQueries({queryKey:['treasury-requests']}),qc.invalidateQueries({queryKey:['treasury-overdue']}),qc.invalidateQueries({queryKey:['treasury-overview']}),qc.invalidateQueries({queryKey:['financial-overview']}),qc.invalidateQueries({queryKey:['treasury-exposure']}),qc.invalidateQueries({queryKey:['treasury-activity']})]);}finally{lock.current=false;}}});
 async function reconcile(){
  if(!pending||lock.current||refreshing)return;
  lock.current=true;setRecovering(true);setRecoveryError(null);
  try{const ensure=captureApiSession();const [list,fresh]=await Promise.all([treasury.requests(),treasury.detail(detail.id)]);ensure();const current=uniqueQueueRow(list.items,detail.id);
   if(!isDraftOwner(sessionStorage,me.id)||sessionStorage.getItem(key)!==JSON.stringify(pending)||!current||!observedTreasuryOutcome(pending,current,fresh))throw Error('Outcome not established. Keep this attempt unresolved and seek operator reconciliation.');
   sessionStorage.removeItem(key);setPending(null);setObserved(true);setConfirm(null);setAction(null);setReason('');m.reset();
   await Promise.all([qc.invalidateQueries({queryKey:['treasury-detail',detail.id]}),qc.invalidateQueries({queryKey:['treasury-requests']})]);
  }catch(e){setRecoveryError(e);}finally{lock.current=false;setRecovering(false);}
 }
 const busy=refreshing||m.isPending||recovering;
 return <section aria-label="Treasury request actions"><h3>Review and execution</h3><p>Requester cannot review or execute their own request. Server checks current role, assignment, approval, funding and execution gates. Cancellation is not a refund.</p>{restored.invalid?<p role="alert">Saved Treasury command or staff session cannot be verified. No new command is available.</p>:pending?<><p role="alert">Unresolved {labels[pending.action]} attempt. No replacement or automatic replay is permitted.</p><button type="button" className="btn btn-secondary" disabled={busy} onClick={()=>void reconcile()}>Reconcile observed server outcome</button></>:choices.length?<form onSubmit={e=>{e.preventDefault();if(valid&&confirm===confirmation&&!busy&&!lock.current){lock.current=true;m.mutate();}}}><fieldset disabled={busy}><legend>Action</legend>{choices.map(v=><label key={v} className="checkbox"><input type="radio" name="treasury-action" checked={action===v} onChange={()=>{setAction(v);setConfirm(null);}}/>{labels[v]}</label>)}{action&&action!=='execute'&&<label className="field"><span className="label">Reason (required for rejection, return or cancellation)</span><textarea maxLength={1000} value={reason} onChange={e=>{setReason(e.target.value);setConfirm(null);}}/></label>}<label className="checkbox"><input type="checkbox" checked={confirm===confirmation} disabled={!valid} onChange={e=>setConfirm(e.target.checked?confirmation:null)}/>Confirm {action?labels[action].toLowerCase():'action'} for {usd(detail.amountCents)} and current version {detail.version}</label></fieldset><button className="btn btn-primary" type="submit" disabled={!valid||confirm!==confirmation||busy}>Submit confirmed action</button></form>:<p>No available action for this request and current assignment.</p>}{observed&&<p role="status">Recorded request outcome reconciled; this does not establish who executed a terminal command.</p>}{recoveryError!==null&&<><ErrorNote error={recoveryError}/><p>Keep the unresolved command for operator review.</p></>}{m.error&&<><ErrorNote error={m.error}/><p role="alert">The command result could not be verified. Review the refreshed server status and recorded contribution/journal before confirming another action. No automatic retry was sent.</p></>}</section>;
}
