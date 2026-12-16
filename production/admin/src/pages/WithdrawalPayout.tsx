import {useState} from 'react';
import {useMutation,useQuery,useQueryClient} from '@tanstack/react-query';
import {payoutCommand,payoutDetail,payoutProof,uploadPayoutProof,type PayoutCommand,type PayoutDetail} from '../api/manualPayouts';
import {treasury} from '../api/treasury';
import {bankDetail} from '../api/bankAccounts';
import {useMe} from '../auth/auth';
import {Card,Loading,ErrorNote,Status} from '../components/ui';
import {EvidencePreview} from '../components/EvidencePreview';
import {dateTime,usd} from '../lib/format';
import {base64,isProofType,validProof} from '../lib/proofFile';
import {BankAccountFacts} from './BankAccountsPage';

export const payoutStatuses=['approved','processing','paid','failed'];
type Action=PayoutCommand['action'];
const labels:Record<Action,string>={claim:'Claim to pay',sent:'Record as sent',release:'Release claim',confirm:'Confirm outcome',failed:'Report failed or returned',dismiss_failure:'Dismiss the failure report'};

// The server refuses an empty reason, so claim and confirm send none.
export const commandBody=(version:number,action:Exclude<Action,'sent'>,reason:string):PayoutCommand=>
 action==='claim'||action==='confirm'?{version,action}:{version,action,reason:reason.trim()};

export function WithdrawalPayout({id}:{id:string}){
 const me=useMe();
 const allowed=me.permissions.includes('treasury.manage');
 const q=useQuery({queryKey:['payout',me.id,id],queryFn:()=>payoutDetail(id),enabled:allowed,retry:false,staleTime:0,refetchOnWindowFocus:false});
 if(!allowed)return null;
 return <Card title="Bank payout">
  {q.isPending?<Loading/>:q.error?<ErrorNote error={q.error}/>:<PayoutBody key={q.data.version} payout={q.data} busy={q.isFetching}/>}
 </Card>;
}

function PayoutBody({payout,busy}:{payout:PayoutDetail;busy:boolean}){
 const me=useMe();const qc=useQueryClient();
 const [showBank,setShowBank]=useState(false);
 const [reference,setReference]=useState(payout.bankReference??'');
 const [sentOn,setSentOn]=useState(payout.sentOn??'');
 const [file,setFile]=useState<File|null>(null);
 const [reason,setReason]=useState('');
 const [action,setAction]=useState<Action|null>(null);
 // The full account number is fetched only on request, because each view is recorded.
 const bank=useQuery({queryKey:['payout-bank',me.id,payout.bankAccountId],queryFn:()=>bankDetail(payout.bankAccountId),enabled:showBank,retry:false,gcTime:0,refetchOnWindowFocus:false});
 const save=useMutation({
  mutationFn:async(chosen:Action)=>{
   const version=payout.version;
   if(chosen==='sent'){
    if(!file||!isProofType(file.type))throw new Error('Attach the transfer proof.');
    const proof=await uploadPayoutProof(payout.id,{filename:file.name,mimeType:file.type,base64:await base64(file)});
    return payoutCommand(payout.id,{version,action:chosen,bankReference:reference.trim(),sentOn,proofDocumentVersionId:proof.documentVersionId});
   }
   return payoutCommand(payout.id,commandBody(version,chosen,reason));
  },
  retry:false,
  onSettled:()=>Promise.all([qc.invalidateQueries({queryKey:['payout',me.id,payout.id]}),qc.invalidateQueries({queryKey:['treasury-withdrawals']})]),
 });
 const disabled=busy||save.isPending;
 const ready:Record<Action,boolean>={
  claim:payout.canClaim,
  release:payout.canRelease&&!!reason.trim(),
  sent:payout.canRecordSent&&!!reference.trim()&&!!sentOn&&validProof(file),
  confirm:payout.canConfirm,
  failed:payout.canRecordFailure&&!!reason.trim(),
  dismiss_failure:payout.canDismissFailure&&!!reason.trim(),
 };
 const offered=(Object.keys(labels) as Action[]).filter(a=>({claim:payout.canClaim,release:payout.canRelease,sent:payout.canRecordSent,confirm:payout.canConfirm,failed:payout.canRecordFailure,dismiss_failure:payout.canDismissFailure})[a]);
 return <>
  <PayoutFacts payout={payout}/>
  {payout.proofMimeType&&<EvidencePreview load={()=>payoutProof(payout.id)} mime={payout.proofMimeType} label="Transfer proof"/>}
  {!me.permissions.includes('bank.verify')?null:!showBank?<button type="button" className="btn btn-secondary" onClick={()=>setShowBank(true)}>Show destination account</button>
   :bank.isPending?<Loading/>:bank.error?<ErrorNote error={bank.error}/>:<BankAccountFacts account={bank.data}/>}
  {payout.canRecordSent&&<fieldset disabled={disabled}><legend>Transfer you sent</legend>
   <label className="field"><span className="label">Bank reference</span><input maxLength={200} value={reference} onChange={e=>{setReference(e.target.value);setAction(null);}}/></label>
   <label className="field"><span className="label">Date sent</span><input type="date" value={sentOn} onChange={e=>{setSentOn(e.target.value);setAction(null);}}/></label>
   <label className="field"><span className="label">Proof (PDF, JPEG or PNG, up to 5 MiB)</span><input type="file" accept=".pdf,.jpg,.jpeg,.png" onChange={e=>{setFile(e.target.files?.[0]??null);setAction(null);}}/></label>
  </fieldset>}
  {payout.canClaim&&<p className="muted">Claim this withdrawal before you send any money.</p>}
  {(payout.canRelease||payout.canRecordFailure||payout.canDismissFailure)&&<label className="field"><span className="label">{payout.canRelease?'Reason for releasing the claim (only if no money was sent)':'Reason for a failure report or its dismissal'}</span><textarea maxLength={1000} value={reason} disabled={disabled} onChange={e=>{setReason(e.target.value);setAction(null);}}/></label>}
  {action===null?<p>{offered.map(a=><button key={a} type="button" className={`btn ${a==='failed'?'btn-danger':'btn-primary'}`} disabled={!ready[a]||disabled} onClick={()=>setAction(a)}>{labels[a]}</button>)}</p>
  :<div role="group" aria-label="Confirm payout step">
   <p>{action==='release'?'Release only if no money was sent. The withdrawal can then be claimed again or rejected.':action!=='confirm'?labels[action]+'?':payout.failureReason?`${usd(payout.amountCents)} returns to the Wallet of ${payout.partyName}.`:`Confirm that ${usd(payout.amountCents)} reached ${payout.partyName}. This cannot be undone.`}</p>
   <button type="button" className="btn btn-primary" disabled={!ready[action]||disabled} onClick={()=>save.mutate(action)}>Confirm: {labels[action].toLowerCase()}</button>{' '}
   <button type="button" className="btn btn-secondary" disabled={save.isPending} onClick={()=>setAction(null)}>Back</button>
  </div>}
  {save.error&&<ErrorNote error={save.error}/>}
  <CancelHold payout={payout} disabled={disabled||busy||save.isPending}/>
 </>;
}

function CancelHold({payout,disabled}:{payout:PayoutDetail;disabled:boolean}){
 const qc=useQueryClient(),[reason,setReason]=useState(''),[confirm,setConfirm]=useState(false);
 const valid=reason.trim().length>=1&&reason.trim().length<=1000;
 const save=useMutation({mutationFn:()=>{if(!payout.canCancel||!valid||!confirm||disabled)throw Error('Review the cancellation.');return treasury.withdrawalDecision(payout.id,{action:'cancel',version:payout.version,reason:reason.trim()});},retry:false,onSuccess:()=>Promise.all([qc.invalidateQueries({queryKey:['payout']}),qc.invalidateQueries({queryKey:['treasury-withdrawals']}),qc.invalidateQueries({queryKey:['withdrawal-audit',payout.id]})])});
 if(!payout.canCancel)return null;
 return <form onSubmit={e=>{e.preventDefault();if(valid&&confirm&&!disabled&&!save.isPending&&!save.isSuccess)save.mutate();}}>
  <p>Cancel and release the hold only if no transfer was recorded. The person who approved or claimed it cannot cancel it. This does not pay the bank.</p>
  <label className="field"><span className="label">Reason for cancellation</span><textarea maxLength={1000} value={reason} disabled={disabled||save.isPending} onChange={e=>{setReason(e.target.value);setConfirm(false);}}/></label>
  <label className="checkbox"><input type="checkbox" checked={confirm} disabled={!valid||disabled||save.isPending} onChange={e=>setConfirm(e.target.checked)}/>Confirm hold release</label>
  <button type="submit" className="btn btn-danger" disabled={!valid||!confirm||disabled||save.isPending||save.isSuccess}>Cancel and release hold</button>
  {save.error&&<ErrorNote error={save.error}/>}
 </form>;
}

export function PayoutFacts({payout}:{payout:PayoutDetail}){
 const rows:[string,string][]=[
  ['Party',`${payout.partyName} (${payout.partyNumber})`],['Legal name',payout.partyLegalName],['Amount',usd(payout.amountCents)],
  ['Bank',`${payout.bankName??'Unavailable'} · ending ${payout.lastFour??'—'}`],['Bound bank revision',payout.bankVersion==null?'—':String(payout.bankVersion)],['Bank reference',payout.bankReference??'—'],['Date sent',payout.sentOn??'—'],
  ['Failure reported',payout.failureReason??'—'],['Confirmed',dateTime(payout.confirmedAt)],
 ];
 const open=payout.status==='approved'||payout.status==='processing';
 const sent=payout.sentOn!==null;
 const note=!open?null:
  !payout.enabled?'Manual payouts are switched off.':
  payout.blockedReason?(sent?'The destination or the party is no longer eligible, so this cannot be confirmed as paid.':'Do not send money. The destination or the party is no longer eligible.'):
  payout.status!=='processing'?null:
  !sent?(payout.claimedByYou?null:'Another staff member has claimed this payout. Do not send money.'):
  !payout.canConfirm&&(payout.failureReason?payout.failedByYou:payout.sentByYou)?'A different staff member must confirm what you recorded.':null;
 return <>
  <dl className="details">
   {rows.map(([label,value])=><div key={label} className="details-row"><dt>{label}</dt><dd><bdi>{value}</bdi></dd></div>)}
   <div className="details-row"><dt>Status</dt><dd><Status value={payout.status}/></dd></div>
  </dl>
  {note&&<p className="muted" role="status">{note}</p>}
 </>;
}
