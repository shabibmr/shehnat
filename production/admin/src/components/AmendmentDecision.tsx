import {useRef,useState} from 'react';
import {captureApiSession} from '../api/client';
import {amendmentActions,decideAmendment,type AmendmentAction} from '../api/amendmentCommands';
import {decodeAmendmentItem,snapshotTotal,type SnapshotStep} from '../api/amendmentRead';
import {humanize,usd} from '../lib/format';
import {ErrorNote,Status} from './ui';
type Item=ReturnType<typeof decodeAmendmentItem>;
function Snapshot({steps,label}:{steps:SnapshotStep[];label:string}){
 return <section aria-label={label}><h4>{label} · Total {usd(snapshotTotal(steps))}</h4>{steps.length?<div className="table-wrap"><table className="table"><thead><tr><th scope="col">Step</th><th scope="col">Owner / assignment</th><th scope="col">Duration / cost</th><th scope="col">Stage / verification</th><th scope="col">Required evidence</th></tr></thead><tbody>{steps.map(s=><tr key={s.id}><td>{s.sequence}. {s.name}<div className="muted">{s.id}</div></td><td>{humanize(s.owner)} · {s.assignee??'Unassigned'}</td><td>{s.duration} days · {usd(s.costCents)}</td><td>{s.stageId} · {s.verificationRequired?'Required':'Not required'}</td><td>{s.requiredDocuments.join(', ')||'None'}</td></tr>)}</tbody></table></div>:<p>No Steps.</p>}</section>;
}
export function AmendmentDecision({item,actorId,reviewer,finance,gate,planRevision,refreshing,onDone}:{item:Item;actorId:string;reviewer:boolean;finance:boolean;gate:boolean;planRevision:number;refreshing:boolean;onDone:()=>Promise<void>}){
 const choices=amendmentActions(item,actorId,reviewer,finance,gate,planRevision),[open,setOpen]=useState(false),[action,setAction]=useState<AmendmentAction|null>(null),[reason,setReason]=useState(''),[confirmation,setConfirmation]=useState<string|null>(null),[busy,setBusy]=useState(false),[error,setError]=useState<unknown>(null),[receipt,setReceipt]=useState<string|null>(null);
 const lock=useRef(false);
 const fingerprint=JSON.stringify([actorId,item.id,item.version,item.before,item.after,item.evidenceId,planRevision,gate,choices,action,reason.trim()]);
 const valid=action!==null&&choices.includes(action)&&reason.trim().length>0&&reason.trim().length<=1000;
 const submit=async()=>{
  if(lock.current||refreshing||!valid||!action||confirmation!==fingerprint||receipt!==null)return;
  lock.current=true;setBusy(true);setError(null);
  try{const ensure=captureApiSession();const result=await decideAmendment(item.id,{version:item.version,action,reason:reason.trim()},item.changesCost);ensure();setReceipt(result.status);setConfirmation(null);await onDone();}
  catch(e){setError(e);setConfirmation(null);}finally{lock.current=false;setBusy(false);}
 };
 if(!choices.length)return null;
 return <section aria-label="Amendment decision"><button type="button" className="btn btn-secondary" aria-expanded={open} disabled={busy} onClick={()=>{setOpen(!open);setConfirmation(null);}}>Review {humanize(item.kind)} · version {item.version}</button>
 {open&&<><p>{item.reason} · Evidence version {item.evidenceId} · Base plan {item.baseRevision} · Current plan {planRevision}</p><p>Reviewer: {item.reviewerId??'Not recorded'} · Finance reviewer: {item.financeId??'Not recorded'}</p>
 <Snapshot label="Before proposal" steps={item.before}/><Snapshot label="Proposed plan" steps={item.after}/>
 <p>Cost difference: {usd(BigInt(snapshotTotal(item.after))-BigInt(snapshotTotal(item.before)))}. {item.changesCost?'A separate finance approval is required.':'No total cost change recorded.'}</p>
 <p>Independent server authorization is required. The current read contract does not disclose the requester; the server checks requester separation, assigned reviewer, finance independence, evidence, stale snapshots and all gates. {gate?'Server-reported amendment gate enabled; other checks still apply.':'Amendment approval is blocked by the closed gate.'}</p>
 <fieldset disabled={busy||refreshing||receipt!==null}><legend>Decision on reviewed snapshots</legend>
 {choices.map(v=><label className="checkbox" key={v}><input type="radio" checked={action===v} onChange={()=>{setAction(v);setConfirmation(null);}}/>{humanize(v)}</label>)}
 <label className="field"><span className="label">Audit reason</span><textarea maxLength={1000} value={reason} onChange={e=>{setReason(e.target.value);setConfirmation(null);}}/></label>
 <label className="checkbox"><input type="checkbox" checked={confirmation===fingerprint} disabled={!valid} onChange={e=>setConfirmation(e.target.checked?fingerprint:null)}/>I reviewed both snapshots, evidence reference, version and selected decision</label>
 <button type="button" className="btn btn-primary" disabled={!valid||confirmation!==fingerprint} onClick={()=>void submit()}>Submit confirmed decision</button>
 </fieldset>{error!==null&&<ErrorNote error={error}/>} {receipt&&<p role="status">Server decision: <Status value={receipt}/></p>}</>}
 </section>;
}
