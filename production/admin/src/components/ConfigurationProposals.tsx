import {useRef,useState} from 'react';
import {useQuery,useQueryClient} from '@tanstack/react-query';
import {useMe} from '../auth/auth';
import {proposalBaseline,proposalHistory,submitProposal} from '../api/configuration-proposals';
import {buildProposalIntent,type ProposalBaseline,type ProposalIntent} from '../api/configuration-proposal-model';
import {ApiError,captureApiSession} from '../api/client';
import {Card,Empty,ErrorNote,Loading} from './ui';
import {dateTime} from '../lib/format';
const pct=(bps:number)=>(bps/100).toFixed(2)+'%';
const labels={shareholderShareBps:'Shareholder share',waiverStandInBps:'Treasury stand-in'};
function ProposalForm({base,stale,onRecorded}:{base:ProposalBaseline;stale:boolean;onRecorded:()=>void}){
 const [share,setShare]=useState(String(base.settings.shareholderShareBps)),[waiver,setWaiver]=useState(String(base.settings.waiverStandInBps)),[reason,setReason]=useState('');
 const [intent,setIntent]=useState<ProposalIntent|null>(null),[error,setError]=useState<unknown>(null),[receipt,setReceipt]=useState<{id:string;revision:number}|null>(null),[busy,setBusy]=useState(false),[confirmedFailure,setConfirmedFailure]=useState(false);
 const lock=useRef(false);
 const draft=buildProposalIntent(base,'00000000-0000-4000-8000-000000000000',share,waiver,reason);
 async function send(){
  if(lock.current||receipt||confirmedFailure)return;
  const command=intent??(draft&&!stale?{...draft,requestId:crypto.randomUUID()}:null);
  if(!command)return;
  lock.current=true;setBusy(true);setError(null);setIntent(command);
  const session=captureApiSession();
  try{const result=await submitProposal(command);session();setReceipt(result);onRecorded();}
  catch(e){setError(e);if(intent===null&&e instanceof ApiError&&[400,403,404,409].includes(e.status))setConfirmedFailure(true);}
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
  {intent&&!receipt&&!confirmedFailure&&<p role="status">Request {intent.requestId}. Retry only this exact request if its outcome is uncertain. Do not create a replacement request until its outcome is reconciled.</p>}
  {error!=null&&<ErrorNote error={error}/>}
  {receipt?<p role="status">Proposal {receipt.id}, revision {receipt.revision}, recorded. No financial rule was activated.</p>:confirmedFailure?<p role="alert">This request was rejected on its initial attempt. Inspect history and reload before preparing another proposal.</p>:<button type="button" className="btn btn-primary" disabled={busy||(!intent&&(!draft||stale))} onClick={()=>void send()}>{busy?'Submitting…':intent?'Retry identical request':'Confirm and submit proposal'}</button>}
 </Card>;
}
function Workspace({ownerId}:{ownerId:string}){
 const qc=useQueryClient(),[cursors,setCursors]=useState<(string|null)[]>([null]),[editBase,setEditBase]=useState<ProposalBaseline|null>(null),[editorEpoch,setEditorEpoch]=useState(0);
 const after=cursors.at(-1)??null;
 const base=useQuery({queryKey:['configuration-proposal-baseline',ownerId],queryFn:proposalBaseline,retry:false,gcTime:0});
 const history=useQuery({queryKey:['configuration-proposal-history',ownerId,after],queryFn:()=>proposalHistory(after),retry:false,gcTime:0});
 const refresh=()=>{setCursors([null]);void qc.invalidateQueries({queryKey:['configuration-proposal-history',ownerId]});void qc.invalidateQueries({queryKey:['configuration-proposal-baseline',ownerId]});};
 const current=base.data?.baseline??null;
 return <>
 <Card title="Financial configuration proposals">
  <p>Review history is read-only. Independent review and publication commands are not available until their authorization is established.</p>
  {base.isPending?<Loading/>:base.error?<ErrorNote error={base.error}/>:current===null?<Empty>{base.data?.reason==='no_approved_rule'?'No effective approved baseline exists. Initial financial rule approval is required.':base.data?.reason==='ambiguous_approved_rule'?'More than one approved rule is effective. Operator reconciliation is required.':'The recorded parameters cannot safely be proposed through this editor.'}</Empty>:<><p>Current approved baseline: revision {current.revision}.</p>{editBase===null&&<button type="button" className="btn btn-secondary" disabled={base.isFetching} onClick={()=>{setEditBase(current);setEditorEpoch(n=>n+1);}}>Prepare proposal</button>}</>}
  <button type="button" className="btn btn-secondary" disabled={base.isFetching||history.isFetching} onClick={refresh}>Refresh evidence</button>
 </Card>
 {editBase&&<ProposalForm key={editorEpoch} base={editBase} stale={base.isFetching||!!base.error||!current||JSON.stringify(current)!==JSON.stringify(editBase)} onRecorded={refresh}/>}
 <Card title="Proposal and review history">
 {history.isPending?<Loading/>:history.error?<ErrorNote error={history.error}/>:<>
 {history.data.items.length===0?<Empty>No proposals recorded on this page.</Empty>:<div className="table-wrap"><table className="table"><thead><tr><th scope="col">Proposal / revision</th><th scope="col">Proposed changes</th><th scope="col">Reason / review evidence</th></tr></thead><tbody>{history.data.items.map(p=><tr key={p.id}><td>{p.id}<div>Revision {p.revision} · Baseline {p.baseRevision}</div><div className="muted">{dateTime(p.createdAt)}</div><div>Proposer: {p.proposerId}</div>{p.supersedesId&&<div>Corrects: {p.supersedesId}</div>}{p.correctionId&&<div>Corrected by: {p.correctionId}</div>}</td><td>{p.changes.map(c=><div key={c.key}>{labels[c.key]}: {pct(c.before)} → {pct(c.after)}</div>)}<div>Reserve Fund: {pct(p.before.reserveShareBps)} → {pct(p.after.reserveShareBps)}</div></td><td>{p.reason}<div>{p.review?<><strong>Recorded decision: {p.review.decision}</strong><div>Reviewer: {p.review.reviewerId}</div><div>{p.review.reason}</div><div>{dateTime(p.review.createdAt)}</div></>:'Pending independent review'}</div><div className="muted">Not publication or execution authority</div></td></tr>)}</tbody></table></div>}
 <button type="button" className="btn btn-secondary" disabled={cursors.length===1||history.isFetching} onClick={()=>setCursors(old=>old.slice(0,-1))}>Previous</button>{' '}
 <button type="button" className="btn btn-secondary" disabled={!history.data.nextCursor||history.isFetching} onClick={()=>{const next=history.data?.nextCursor;if(next)setCursors(old=>[...old,next]);}}>Next</button></>}
 </Card></>;
}
export function ConfigurationProposals(){const me=useMe();return <Workspace key={me.id} ownerId={me.id}/>;}
