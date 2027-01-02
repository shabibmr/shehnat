import {useRef,useState} from 'react';
import {useQuery,useQueryClient} from '@tanstack/react-query';
import {useMe} from '../auth/auth';
import {captureApiSession} from '../api/client';
import {readCancellation,readCancellationDiscovery,cancellationFingerprint,submitCancellation,type CancellationAction} from '../api/adminReviewModels';
import {draftKey,isDraftOwner} from '../lib/draftStorage';
import {observedCancellation,validateCancellationEvidence,type CancellationIntent as Intent} from '../lib/cancellationEvidence';
import {TreasurySettlementDiagnostics} from './TreasurySettlementDiagnostics';
import {usd,dateTime,humanize} from '../lib/format';
import {Card,Empty,ErrorNote,Loading,Status} from './ui';
import { ExportButtons } from './ExportButtons';
import { cancellationReport } from '../lib/reports';
function recover(owner:string,key:string,listingId:string):{intent:Intent|null;invalid:boolean}{
 try{if(!isDraftOwner(sessionStorage,owner))return {intent:null,invalid:true};const raw=sessionStorage.getItem(key);if(raw===null)return {intent:null,invalid:false};const x=JSON.parse(raw) as Intent;
 if(!x||x.listingId!==listingId||!['propose','approve','reject','execute'].includes(x.action)||!Number.isSafeInteger(x.listingVersion)||x.listingVersion<1||typeof x.reason!=='string'||!x.reason.trim()||x.reason.length>1000||x.action!=='propose'&&(!x.requestId||!Number.isSafeInteger(x.requestVersion)))return {intent:null,invalid:true};return {intent:x,invalid:false};
 }catch{return {intent:null,invalid:true};}
}
export function CancellationReviewPanel({listingId}:{listingId:string}){
 const me=useMe(),qc=useQueryClient(),key=draftKey(me.id,'cancellation:'+listingId);
 const [offset,setOffset]=useState(0),[restored]=useState(()=>recover(me.id,key,listingId)),[pending,setPending]=useState<Intent|null>(restored.intent),[action,setAction]=useState<CancellationAction|null>(null),[reason,setReason]=useState(''),[confirm,setConfirm]=useState<string|null>(null),[busy,setBusy]=useState(false),[error,setError]=useState<unknown>(null),[receipt,setReceipt]=useState<string|null>(null);
 const lock=useRef(false);
 const q=useQuery({queryKey:['cancellation-review',listingId,offset,me.id],queryFn:async()=>validateCancellationEvidence(await readCancellation(listingId,offset),offset),retry:false});
 const d=q.error?undefined:q.data,fingerprint=d?cancellationFingerprint(d):null,confirmation=JSON.stringify([me.id,fingerprint,action,reason.trim()]);
 const valid=!!d&&action!==null&&d.actions[action]===true&&reason.trim().length>0&&reason.trim().length<=1000&&!q.isFetching&&!pending&&!restored.invalid;
 async function refresh(){await Promise.all([qc.invalidateQueries({queryKey:['cancellation-review',listingId]}),qc.invalidateQueries({queryKey:['cancellation-discovery']}),qc.invalidateQueries({queryKey:['listing-funding-reconciliation',listingId]}),qc.invalidateQueries({queryKey:['staff-listing',listingId]}),qc.invalidateQueries({queryKey:['treasury-exposure']}),qc.invalidateQueries({queryKey:['treasury-overview']}),qc.invalidateQueries({queryKey:['financial-overview']}),qc.invalidateQueries({queryKey:['treasury-activity']}),qc.invalidateQueries({queryKey:['treasury-requests']}),qc.invalidateQueries({queryKey:['treasury-overdue']})]);}
 async function submit(){
  if(lock.current||!d||!action||!valid||confirm!==confirmation)return;
  lock.current=true;setBusy(true);setError(null);
  try{if(!isDraftOwner(sessionStorage,me.id)||sessionStorage.getItem(key)!==null)throw Error('Unresolved request or changed session');
   const ensure=captureApiSession(),fresh=validateCancellationEvidence(await readCancellation(listingId,offset),offset);ensure();
   if(cancellationFingerprint(fresh)!==fingerprint||!fresh.actions[action])throw Error('Cancellation evidence changed. Refresh and review again.');
   if(!isDraftOwner(sessionStorage,me.id)||sessionStorage.getItem(key)!==null)throw Error('Unresolved request or changed session');
   const intent:Intent={action,listingId,listingVersion:action==='propose'?fresh.listingVersion:fresh.request!.listingVersion,requestId:action==='propose'?null:fresh.request?.id??null,requestVersion:action==='propose'?null:fresh.request?.version??null,priorRequestId:fresh.request?.id??null,reason:reason.trim()};
   sessionStorage.setItem(key,JSON.stringify(intent));setPending(intent);
   const result=await submitCancellation(fresh,action,intent.reason);ensure();
   const posted=validateCancellationEvidence(await readCancellation(listingId,offset),offset);ensure();
   if(!observedCancellation(intent,posted,me.id)||posted.request?.id!==result.id||posted.request.version!==result.version||!isDraftOwner(sessionStorage,me.id)||sessionStorage.getItem(key)!==JSON.stringify(intent))throw Error('Committed cancellation outcome could not be verified; keep attempt unresolved');
   sessionStorage.removeItem(key);setPending(null);setReceipt(result.id+' · '+result.status+' · version '+result.version);setConfirm(null);setAction(null);setReason('');
  }catch(e){setError(e);setConfirm(null);}finally{lock.current=false;setBusy(false);await refresh();}
 }
 async function reconcile(){
  if(lock.current||!pending||q.isFetching)return;
  lock.current=true;setBusy(true);setError(null);
  try{const ensure=captureApiSession(),fresh=validateCancellationEvidence(await readCancellation(listingId,offset),offset);ensure();
   if(!isDraftOwner(sessionStorage,me.id)||sessionStorage.getItem(key)!==JSON.stringify(pending)||!observedCancellation(pending,fresh,me.id))throw Error('Outcome not established. Keep the attempt unresolved and seek operator review.');
   sessionStorage.removeItem(key);setPending(null);setReceipt('Recorded server outcome reconciled; execution actor attribution is not established by this report.');setConfirm(null);setAction(null);setReason('');
  }catch(e){setError(e);}finally{lock.current=false;setBusy(false);await refresh();}
 }
 return <Card title="Cancellation and original-source refunds">
 <ExportButtons report="cancellation-refunds" name="Cancellation and refunds" entityId={listingId} build={() => cancellationReport(listingId)} />
 <p>Server evidence and independent owner controls. No refund destination can be edited. All actual actions remain subject to the existing cancellation preflight, restrictions, exact ledger checks and execution gates.</p>
 {q.isPending?<Loading/>:q.error?<ErrorNote error={q.error}/>:<>
 <p>Listing {d!.listingStatus} · version {d!.listingVersion} · refund gate {d!.executionEnabled?'Enabled':'Closed'} · As of {dateTime(d!.asOf)}</p>
 <p>Gross {usd(d!.grossCents)} · Refunded {usd(d!.refundedCents)} · Escrow {usd(d!.escrowCents)} · Contributions {d!.contributionCount} · Unmatched {d!.unmatchedCount}</p>
 {d!.request?<p>Request {d!.request.id} · <Status value={d!.request.status}/> · version {d!.request.version} · Maker {d!.request.requestedBy} · Checker {d!.request.decidedBy??'None'} · {d!.request.reason} · {d!.request.decisionReason??'No decision reason'}</p>:<Empty>No cancellation request.</Empty>}
 <h3>Original-source evidence</h3>{d!.items.length?<ul className="list">{d!.items.map(e=><li key={e.contributionId}>{humanize(e.source)} · {usd(e.amountCents)} · Original source account {e.sourceAccountId}<p>Contribution {e.contributionId} · Journal {e.originalJournalId} · {e.originalMatched?'Matched':'Mismatch'}</p>{e.refundId&&<p>Refund {e.refundId} · {usd(e.refundCents)} · Reversal journal {e.refundJournalId} · {e.refundMatched?'Original source matched':'Mismatch'}</p>}</li>)}</ul>:<Empty>No contributions on this page.</Empty>}
 <button type="button" className="btn btn-secondary" disabled={offset===0||busy||q.isFetching} onClick={()=>{setConfirm(null);setOffset(Math.max(0,offset-100));}}>Previous</button>{' '}<button type="button" className="btn btn-secondary" disabled={!d!.hasMore||offset>=100000||busy||q.isFetching} onClick={()=>{setConfirm(null);setOffset(offset+100);}}>Next</button>
 {restored.invalid?<p role="alert">Saved command or staff session cannot be verified.</p>:pending?<><p role="alert">Unresolved {pending.action} attempt. No replacement or automatic replay is permitted.</p><button type="button" className="btn btn-secondary" disabled={busy||q.isFetching} onClick={()=>void reconcile()}>Reconcile observed server outcome</button></>:<fieldset disabled={busy||q.isFetching}><legend>Authorized actions</legend>
 {(Object.keys(d!.actions) as CancellationAction[]).filter(x=>d!.actions[x]).map(x=><label className="checkbox" key={x}><input type="radio" checked={action===x} onChange={()=>{setAction(x);setConfirm(null);}}/>{x==='execute'?'Execute exact original-source refunds':humanize(x)}</label>)}
 {!Object.values(d!.actions).some(Boolean)&&<p>No actions available in current state.</p>}
 <label className="field"><span className="label">Audit reason</span><textarea maxLength={1000} value={reason} onChange={e=>{setReason(e.target.value);setConfirm(null);}}/></label>
 <label className="checkbox"><input type="checkbox" checked={confirm===confirmation} disabled={!valid} onChange={e=>setConfirm(e.target.checked?confirmation:null)}/>Confirm reviewed request, exact amounts, source evidence and selected action</label>
 <button type="button" className="btn btn-primary" disabled={!valid||confirm!==confirmation} onClick={()=>void submit()}>Submit confirmed action</button></fieldset>}
 </>}
 {error!==null&&<ErrorNote error={error}/>} {receipt&&<p role="status">Receipt: {receipt}</p>}
 </Card>;
}
export function CancellationWorkspace(){
 const me=useMe(),[offset,setOffset]=useState(0),[selected,setSelected]=useState<string|null>(null);
 const q=useQuery({queryKey:['cancellation-discovery',offset,me.id],queryFn:()=>readCancellationDiscovery(offset),retry:false});
 return <><Card title="Find cancellation listing">{q.isPending?<Loading/>:q.error?<ErrorNote error={q.error}/>:<><label className="field"><span className="label">Listing</span><select value={selected??''} onChange={e=>setSelected(e.target.value||null)}><option value="">Select listing</option>{q.data.items.map(x=><option key={x.listingId} value={x.listingId}>{x.listingNumber} · {x.listingName} · {x.requestStatus??x.listingStatus}</option>)}</select></label><button type="button" className="btn btn-secondary" disabled={offset===0||q.isFetching} onClick={()=>{setSelected(null);setOffset(Math.max(0,offset-100));}}>Previous</button>{' '}<button type="button" className="btn btn-secondary" disabled={!q.data.hasMore||offset>=100000||q.isFetching} onClick={()=>{setSelected(null);setOffset(offset+100);}}>Next</button></>}</Card>{selected&&!q.error&&q.data?.items.some(x=>x.listingId===selected)&&<><CancellationReviewPanel key={me.id+':'+selected} listingId={selected}/><TreasurySettlementDiagnostics key={me.id+':diagnostic:'+selected} listingId={selected}/></>}</>;
}
