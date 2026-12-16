import {useState} from 'react';
import {useMutation,useQuery,useQueryClient} from '@tanstack/react-query';
import {decideReversal,requestReversal,reversalState,type ReversalState} from '../api/manualTopups';
import {useMe} from '../auth/auth';
import {Loading,ErrorNote} from '../components/ui';
import {usd} from '../lib/format';

type Step='request'|'approve'|'reject';

export function TopupReversal({topupId,amountCents,partyName}:{topupId:string;amountCents:string;partyName:string}){
 const me=useMe();
 const q=useQuery({queryKey:['topup-reversal',me.id,topupId],queryFn:()=>reversalState(topupId),retry:false,staleTime:0,refetchOnWindowFocus:false});
 if(q.isPending)return <Loading/>;
 if(q.error)return <ErrorNote error={q.error}/>;
 return <Reversal key={`${q.data.id}-${q.data.version}`} state={q.data} busy={q.isFetching} amountCents={amountCents} partyName={partyName}/>;
}

function Reversal({state,busy,amountCents,partyName}:{state:ReversalState;busy:boolean;amountCents:string;partyName:string}){
 const me=useMe();const qc=useQueryClient();
 const [reason,setReason]=useState('');
 const [step,setStep]=useState<Step|null>(null);
 const save=useMutation({
  mutationFn:(chosen:Step)=>{
   if(chosen==='request')return requestReversal(state.topupId,reason.trim());
   if(!state.id||!state.version)throw new Error('Reload and check this reversal.');
   return decideReversal(state.id,{version:state.version,action:chosen,reason:reason.trim()});
  },
  retry:false,
  onSettled:()=>Promise.all(['topup-reversal','topup-reversals','topup','topups'].map(k=>qc.invalidateQueries({queryKey:[k,me.id]}))),
 });
 const disabled=busy||save.isPending;
 const pending=state.status==='pending';
 const note=state.reversedAt?'This entry has been reversed. The same bank reference can be recorded again.':
  pending?(state.requestedByYou?'You asked for this reversal. A different staff member must decide it.':
   state.insufficientFunds?'The Wallet no longer holds this amount, so this cannot be approved. Take it to the owner.':
   state.ownerApprovalRequired&&!state.canApprove?'Only the owner can approve this amount.':null):null;
 const needsReason=step==='request'||step==='reject';
 return <section aria-label="Reversal">
  <h3>Reversal</h3>
  {state.reason&&<p>Reason given: <bdi>{state.reason}</bdi></p>}
  {state.status==='rejected'&&<p className="muted">The last request was rejected: <bdi>{state.decisionReason}</bdi></p>}
  {note&&<p className="muted" role="status">{note}</p>}
  {(state.canRequest||state.canDecide)&&<>
   <label className="field"><span className="label">{state.canRequest?'Why this entry is wrong':'Reason (required to reject)'}</span>
    <textarea rows={3} maxLength={1000} value={reason} disabled={disabled} onChange={e=>{setReason(e.target.value);setStep(null);}}/></label>
   {step===null?<p>
    {state.canRequest&&<button type="button" className="btn btn-danger" disabled={!reason.trim()||disabled} onClick={()=>setStep('request')}>Ask to reverse</button>}
    {state.canDecide&&<><button type="button" className="btn btn-danger" disabled={!state.canApprove||disabled} onClick={()=>setStep('approve')}>Approve reversal</button>{' '}
     <button type="button" className="btn btn-secondary" disabled={!reason.trim()||disabled} onClick={()=>setStep('reject')}>Reject reversal</button></>}
   </p>:<div role="group" aria-label="Confirm reversal step">
    <p>{step==='approve'?`${usd(amountCents)} will be taken out of the Wallet of ${partyName}.`:step==='request'?'Send this reversal for a second person to approve?':'Keep the Top-up and close this request?'}</p>
    <button type="button" className="btn btn-danger" disabled={disabled||(needsReason&&!reason.trim())} onClick={()=>save.mutate(step)}>Confirm: {step==='request'?'ask to reverse':step+' reversal'}</button>{' '}
    <button type="button" className="btn btn-secondary" disabled={save.isPending} onClick={()=>setStep(null)}>Back</button>
   </div>}
  </>}
  {save.error&&<ErrorNote error={save.error}/>}
 </section>;
}
