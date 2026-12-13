import {useState} from 'react';
import {useMutation,useQueryClient} from '@tanstack/react-query';
import {useMe} from '../auth/auth';
import {treasury,type TreasuryDetail,type TreasuryRequest} from '../api/treasury';
import {treasuryActions,type TreasuryAction} from '../lib/treasuryPolicy';
import {captureApiSession} from '../api/client';
import {treasuryFingerprint} from '../lib/treasuryPolicy';
import {ErrorNote} from './ui';
import {usd} from '../lib/format';
import {assertTreasuryActionReceipt,assertTreasuryExecutionReadback} from '../lib/treasuryEvidence';
const labels:Record<TreasuryAction,string>={assign:'Assign to me',unassign:'Unassign',approve:'Approve',reject:'Reject',return:'Return',execute:'Execute approved funding',cancel:'Cancel approved reservation'};
export function TreasuryRequestActions({row,detail,refreshing}:{row:TreasuryRequest;detail:TreasuryDetail;refreshing:boolean}){
 const me=useMe(),qc=useQueryClient(),[action,setAction]=useState<TreasuryAction|null>(null),[reason,setReason]=useState(''),[confirm,setConfirm]=useState<string|null>(null);
 const choices=treasuryActions(row,detail,me.id);
 const fingerprint=treasuryFingerprint(row,detail),confirmation=JSON.stringify([me.id,fingerprint,action,reason.trim()]);
 const valid=action!==null&&choices.includes(action)&&detail.version!==null&&reason.trim().length<=1000&&(!['reject','return','cancel'].includes(action)||!!reason.trim());
 const m=useMutation({mutationFn:async()=>{
  if(!valid||confirm!==confirmation||refreshing||!action||detail.version===null)throw Error('Refresh and confirm the current request.');
  const ensure=captureApiSession();const [list,fresh]=await Promise.all([treasury.requests(),treasury.detail(detail.id)]);ensure();const current=list.items.find(x=>x.id===detail.id);
  if(!current||treasuryFingerprint(current,fresh)!==fingerprint||!treasuryActions(current,fresh,me.id).includes(action))throw Error('Treasury evidence changed. Review again.');
  const receipt=action==='execute'?await treasury.execute(detail.id):action==='cancel'?await treasury.cancel(detail.id,{version:detail.version,reason:reason.trim()}):await treasury.review(detail.id,{version:detail.version,action,...(action==='assign'?{assigneeId:me.id}:{}),...(reason.trim()?{reason:reason.trim()}:{})});
  ensure();assertTreasuryActionReceipt(action,detail.id,detail.version,me.id,receipt);
  if(action==='execute'){const posted=await treasury.detail(detail.id);ensure();assertTreasuryExecutionReadback(fresh,receipt,posted);}
  return receipt;
 },retry:false,onSuccess:()=>{setConfirm(null);setAction(null);setReason('');},onError:()=>setConfirm(null),onSettled:async()=>{await Promise.all([qc.invalidateQueries({queryKey:['treasury-detail',detail.id]}),qc.invalidateQueries({queryKey:['treasury-requests']}),qc.invalidateQueries({queryKey:['treasury-overdue']}),qc.invalidateQueries({queryKey:['treasury-overview']}),qc.invalidateQueries({queryKey:['financial-overview']}),qc.invalidateQueries({queryKey:['treasury-exposure']}),qc.invalidateQueries({queryKey:['treasury-activity']})]);}});
 const busy=refreshing||m.isPending;
 return <section aria-label="Treasury request actions"><h3>Review and execution</h3><p>Requester cannot review or execute their own request. Server checks current role, assignment, approval, funding and execution gates. Cancellation is not a refund.</p>{choices.length?<form onSubmit={e=>{e.preventDefault();if(valid&&confirm===confirmation&&!busy)m.mutate();}}><fieldset disabled={busy}><legend>Action</legend>{choices.map(v=><label key={v} className="checkbox"><input type="radio" name="treasury-action" checked={action===v} onChange={()=>{setAction(v);setConfirm(null);}}/>{labels[v]}</label>)}{action&&action!=='execute'&&<label className="field"><span className="label">Reason (required for rejection, return or cancellation)</span><textarea maxLength={1000} value={reason} onChange={e=>{setReason(e.target.value);setConfirm(null);}}/></label>}<label className="checkbox"><input type="checkbox" checked={confirm===confirmation} disabled={!valid} onChange={e=>setConfirm(e.target.checked?confirmation:null)}/>Confirm {action?labels[action].toLowerCase():'action'} for {usd(detail.amountCents)} and current version {detail.version}</label></fieldset><button className="btn btn-primary" type="submit" disabled={!valid||confirm!==confirmation||busy}>Submit confirmed action</button></form>:<p>No available action for this request and current assignment.</p>}{m.error&&<><ErrorNote error={m.error}/><p role="alert">The command result could not be verified. Review the refreshed server status and recorded contribution/journal before confirming another action. No automatic retry was sent.</p></>}</section>;
}
