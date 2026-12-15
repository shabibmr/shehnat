import {useRef,useState} from 'react';
import {useQuery,useQueryClient} from '@tanstack/react-query';
import {useMe} from '../auth/auth';
import {proposalBaseline,proposalHistory,submitProposal,reconcileProposal} from '../api/configuration-proposals';
import {buildProposalIntent,type ProposalBaseline,type ProposalIntent} from '../api/configuration-proposal-model';
import {captureApiSession} from '../api/client';
import {loadPendingProposal,savePendingProposal,clearRecordedProposal,type PendingProposal} from '../lib/proposal-recovery';
import {Card,Empty,ErrorNote,Loading} from './ui';
import {dateTime} from '../lib/format';
const pct=(bps:number)=>(bps/100).toFixed(2)+'%';
const labels={shareholderShareBps:'Shareholder share',waiverStandInBps:'Treasury stand-in'};
function ProposalForm({base,stale,ownerId,recovered,onRecorded,onReset}:{base:ProposalBaseline;stale:boolean;ownerId:string;recovered:PendingProposal|null;onRecorded:()=>void;onReset:()=>void}){
 const [share,setShare]=useState(String(recovered?.intent.changes.shareholderShareBps??base.settings.shareholderShareBps)),[waiver,setWaiver]=useState(String(recovered?.intent.changes.waiverStandInBps??base.settings.waiverStandInBps)),[reason,setReason]=useState(recovered?.intent.reason??'');
 const [intent,setIntent]=useState<ProposalIntent|null>(recovered?.intent??null),[error,setError]=useState<unknown>(null),[receipt,setReceipt]=useState<{id:string;revision:number}|null>(null),[busy,setBusy]=useState(false),[notObserved,setNotObserved]=useState(false);
 const lock=useRef(false);
 const draft=buildProposalIntent(base,'00000000-0000-4000-8000-000000000000',share,waiver,reason);
 async function send(checkOnly=false){
  if(lock.current||receipt||(checkOnly&&!intent))return;
  const command=intent??(draft&&!stale?{...draft,requestId:crypto.randomUUID()}:null);
  if(!command)return;
  lock.current=true;setBusy(true);setError(null);setNotObserved(false);
  const session=captureApiSession();
  try{
   session();const pending=savePendingProposal(sessionStorage,ownerId,{base,intent:command});setIntent(pending.intent);
   const outcome=checkOnly?await reconcileProposal(pending.intent):{state:'recorded' as const,receipt:await submitProposal(pending.intent)};
   session();if(outcome.state==='not_observed'){setNotObserved(true);return;}
   clearRecordedProposal(sessionStorage,ownerId,pending);setReceipt(outcome.receipt);onRecorded();
  }catch(e){setError(e);}
  finally{lock.current=false;setBusy(false);}
 }
 const frozen=intent!==null||busy||receipt!==null;
 return <Card title="Propose a financial configuration revision">
  <p>Approved baseline revision {base.revision}. One basis point is 0.01%. Submission records a proposal only; it does not approve, publish or activate any rule.</p>
  <p>Current shareholder share: {pct(base.settings.shareholderShareBps)} · Reserve Fund: {pct(base.settings.reserveShareBps)} · Treasury stand-in: {pct(base.settings.waiverStandInBps)}</p>
  <label className="field"><span className="label">Shareholder allocation (basis points)</span><input inputMode="numeric" value={share} onChange={e=>setShare(e.target.value)} disabled={frozen} maxLength={5}/></label>
  <label className="field"><span className="label">Treasury stand-in (basis points)</span><input inputMode="numeric" value={waiver} onChange={e=>setWaiver(e.target.value)} disabled={frozen} maxLength={5}/></label>
  <label className="field"><span className="label">Proposal reason (required)</span><textarea value={reason} onChange={e=>setReason(e.target.value)} disabled={frozen} maxLength={1000}/></label>
  {draft&&<p>Proposed Reserve Fund allocation: {pct(10000-Number(share))}. Deposit timeout remains unchanged.</p>}
  {stale&&!intent&&<p role="alert">The approved baseline changed. Reload this editor before submitting.</p>}
  {intent&&!receipt&&<p role="status">Request {intent.requestId} is retained in this tab across reloads. Retry only the identical request; if it remains unresolved, contact an operator before preparing another proposal. Signing out clears private tab storage, not server records.</p>}
  {notObserved&&<p role="status">No committed receipt was observed. The request may still be in progress. Keep the original request; no new proposal was submitted by this check.</p>}
  {intent&&!receipt&&<button type="button" className="btn btn-secondary" disabled={busy} onClick={()=>void send(true)}>Check recorded outcome</button>}
  {error!=null&&<ErrorNote error={error}/>}
  {receipt?<p role="status">Proposal {receipt.id}, revision {receipt.revision}, recorded. No financial rule was activated. <button type="button" className="btn btn-secondary" onClick={onReset}>Prepare another proposal</button></p>:<button type="button" className="btn btn-primary" disabled={busy||(!intent&&(!draft||stale))} onClick={()=>void send()}>{busy?'Submitting…':intent?'Retry identical request':'Confirm and submit proposal'}</button>}
 </Card>;
}
function Workspace({ownerId}:{ownerId:string}){
 const [recovery,setRecovery]=useState<{pending:PendingProposal|null;blocked:boolean}>(()=>{try{return {pending:loadPendingProposal(sessionStorage,ownerId),blocked:false};}catch{return {pending:null,blocked:true};}});
 const qc=useQueryClient(),[cursors,setCursors]=useState<(string|null)[]>([null]),[editBase,setEditBase]=useState<ProposalBaseline|null>(recovery.pending?.base??null),[editorEpoch,setEditorEpoch]=useState(0);
 const after=cursors.at(-1)??null;
 const base=useQuery({queryKey:['configuration-proposal-baseline',ownerId],queryFn:proposalBaseline,retry:false,gcTime:0});
 const history=useQuery({queryKey:['configuration-proposal-history',ownerId,after],queryFn:()=>proposalHistory(after),retry:false,gcTime:0});
 const refresh=()=>{setCursors([null]);void qc.invalidateQueries({queryKey:['configuration-proposal-history',ownerId]});void qc.invalidateQueries({queryKey:['configuration-proposal-baseline',ownerId]});};
 const current=base.data?.baseline??null;
 return <>
 <Card title="Financial configuration proposals">
  <p>Review history is read-only. Independent review and publication commands are not available until their authorization is established.</p>
  {base.isPending?<Loading/>:base.error?<ErrorNote error={base.error}/>:current===null?<Empty>{base.data?.reason==='no_approved_rule'?'No effective approved baseline exists. Initial financial rule approval is required.':base.data?.reason==='ambiguous_approved_rule'?'More than one approved rule is effective. Operator reconciliation is required.':'The recorded parameters cannot safely be proposed through this editor.'}</Empty>:<><p>Current approved baseline: revision {current.revision}.</p>{editBase===null&&!recovery.blocked&&<button type="button" className="btn btn-secondary" disabled={base.isFetching} onClick={()=>{setEditBase(current);setEditorEpoch(n=>n+1);}}>Prepare proposal</button>}</>}
  {recovery.blocked&&<p role="alert">Stored proposal recovery is unavailable or invalid. Do not submit a new request until an operator reconciles any prior submission.</p>}
  <button type="button" className="btn btn-secondary" disabled={base.isFetching||history.isFetching} onClick={refresh}>Refresh evidence</button>
 </Card>
 {editBase&&!recovery.blocked&&<ProposalForm key={editorEpoch} ownerId={ownerId} recovered={recovery.pending} base={editBase} stale={base.isFetching||!!base.error||!current||JSON.stringify(current)!==JSON.stringify(editBase)} onRecorded={refresh} onReset={()=>{setRecovery({pending:null,blocked:false});setEditBase(null);setEditorEpoch(n=>n+1);}}/>}
 <Card title="Proposal and review history">
 {history.isPending?<Loading/>:history.error?<ErrorNote error={history.error}/>:<>
 {history.data.items.length===0?<Empty>No proposals recorded on this page.</Empty>:<div className="table-wrap"><table className="table"><thead><tr><th scope="col">Proposal / revision</th><th scope="col">Proposed changes</th><th scope="col">Reason / review evidence</th></tr></thead><tbody>{history.data.items.map(p=><tr key={p.id}><td>{p.id}<div>Revision {p.revision} · Baseline {p.baseRevision}</div><div className="muted">{dateTime(p.createdAt)}</div><div>Proposer: {p.proposerId}</div>{p.supersedesId&&<div>Corrects: {p.supersedesId}</div>}{p.correctionId&&<div>Corrected by: {p.correctionId}</div>}</td><td>{p.changes.map(c=><div key={c.key}>{labels[c.key]}: {pct(c.before)} → {pct(c.after)}</div>)}<div>Reserve Fund: {pct(p.before.reserveShareBps)} → {pct(p.after.reserveShareBps)}</div></td><td>{p.reason}<div>{p.review?<><strong>Recorded decision: {p.review.decision}</strong><div>Reviewer: {p.review.reviewerId}</div><div>{p.review.reason}</div><div>{dateTime(p.review.createdAt)}</div></>:'Pending independent review'}</div><div className="muted">Not publication or execution authority</div></td></tr>)}</tbody></table></div>}
 <button type="button" className="btn btn-secondary" disabled={cursors.length===1||history.isFetching} onClick={()=>setCursors(old=>old.slice(0,-1))}>Previous</button>{' '}
 <button type="button" className="btn btn-secondary" disabled={!history.data.nextCursor||history.isFetching} onClick={()=>{const next=history.data?.nextCursor;if(next)setCursors(old=>[...old,next]);}}>Next</button></>}
 </Card></>;
}
export function ConfigurationProposals(){const me=useMe();return <Workspace key={me.id} ownerId={me.id}/>;}
