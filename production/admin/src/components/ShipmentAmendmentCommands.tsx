import {useRef,useState} from 'react';
import {useQuery,useQueryClient} from '@tanstack/react-query';
import {useMe} from '../auth/auth';
import {captureApiSession} from '../api/client';
import {overrun} from '../api/overrun';
import {operations} from '../api/operations';
import {readShipmentAmendments} from '../api/amendmentRead';
import {buildIntent,decodeIntent,submitAmendment,incidentActions,decideIncident,type Intent,type ProposalKind,type IncidentAction} from '../api/amendmentCommands';
import {draftKey,isDraftOwner} from '../lib/draftStorage';
import {ErrorNote,Status} from './ui';
import {humanize,usd} from '../lib/format';
import {AmendmentDecision} from './AmendmentDecision';
import {IncidentProposal} from './IncidentProposal';

type Projection=Awaited<ReturnType<typeof readShipmentAmendments>>;
type Execution=Awaited<ReturnType<typeof operations.execution>>;
function recover(owner:string,key:string,shipmentId:string):{intent:Intent|null;invalid:boolean}{
 try{if(!isDraftOwner(sessionStorage,owner))return {intent:null,invalid:true};const raw=sessionStorage.getItem(key);return {intent:raw===null?null:decodeIntent(JSON.parse(raw),shipmentId),invalid:false};}catch{return {intent:null,invalid:true};}
}
function ProposalForm({shipmentId,projection,execution,refreshing,owner,onDone}:{shipmentId:string;projection:Projection;execution:Execution;refreshing:boolean;owner:string;onDone:()=>Promise<void>}){
 const storageKey=draftKey(owner,'amendment-intent:'+shipmentId);
 const [restored]=useState(()=>recover(owner,storageKey,shipmentId));
 const [pending,setPending]=useState<Intent|null>(restored.intent),[stepId,setStepId]=useState(''),[kind,setKind]=useState<ProposalKind>('duration'),[value,setValue]=useState(''),[reason,setReason]=useState(''),[doc,setDoc]=useState(''),[confirmed,setConfirmed]=useState(false),[busy,setBusy]=useState(false),[error,setError]=useState<unknown>(null),[receipt,setReceipt]=useState<string|null>(null);
 const lock=useRef(false);
 const candidates=projection.plan.filter(s=>execution.steps.some(x=>x.id===s.id&&x.status==='pending'));
 const step=candidates.find(s=>s.id===stepId);
 let draft:Intent|null=null;
 if(step&&!refreshing){try{draft=buildIntent(shipmentId,'01900000-0000-7000-8000-000000000001',step.id,projection.planRevision,execution.version,kind,value,reason,doc);if(kind==='duration'&&draft.body.value===step.duration||kind==='assigned_user'&&draft.body.value===step.assignee)draft=null;}catch{/* incomplete */}}
 const submit=async()=>{
  if(lock.current||!confirmed||refreshing||restored.invalid||(!pending&&!draft))return;
  lock.current=true;setBusy(true);setError(null);
  try{
   if(!isDraftOwner(sessionStorage,owner))throw Error('Staff session changed');
   const ensureSession=captureApiSession();
   const intent=pending??buildIntent(shipmentId,crypto.randomUUID(),stepId,projection.planRevision,execution.version,kind,value,reason,doc);
   sessionStorage.setItem(storageKey,JSON.stringify(intent));setPending(intent);
   const result=await submitAmendment(intent);ensureSession();
   if(!isDraftOwner(sessionStorage,owner))throw Error('Staff session changed');
   sessionStorage.removeItem(storageKey);setPending(null);setConfirmed(false);setReceipt(result.id+' · '+result.status);setStepId('');setReason('');setDoc('');setValue('');
   await onDone();
  }catch(e){setError(e);}finally{lock.current=false;setBusy(false);}
 };
 return <section aria-label="Amendment proposal"><h3>Propose a Step change</h3>
 <p>Only pending Steps can be proposed. The server checks revision, evidence, authorization and current commitments. A proposal does not change the approved plan. Skip may change cost and requires the existing reviewer and finance process.</p>
 {restored.invalid?<p role="alert">Saved proposal or staff session cannot be verified. Submission blocked; reconcile the previous request first.</p>:<>
 {pending?<div><p>Recover the exact saved proposal. No new key is created.</p><p>Step {pending.body.stepId} · {humanize(pending.body.kind)} · Value {pending.body.value===null?'None / clear':String(pending.body.value)} · Plan {pending.body.planRevision} · Execution {pending.body.executionVersion}</p><p>Reason: {pending.body.reason} · Evidence: {pending.body.documentVersionId}</p></div>:<fieldset disabled={busy||refreshing}>
 <legend>Proposal details</legend>
 <label className="field"><span className="label">Pending Step</span><select value={stepId} onChange={e=>{setStepId(e.target.value);setConfirmed(false);}}><option value="">Choose Step</option>{candidates.map(s=><option key={s.id} value={s.id}>{s.sequence}. {s.name}</option>)}</select></label>
 {step&&<p>Current: {step.duration} days · {usd(step.costCents)} · Assignee {step.assignee??'Unassigned'}</p>}
 <label className="field"><span className="label">Change</span><select value={kind} onChange={e=>{setKind(e.target.value as ProposalKind);setValue('');setConfirmed(false);}}><option value="duration">Duration</option><option value="assigned_user">Assignment</option><option value="skip">Skip proposal</option></select></label>
 {kind!=='skip'&&<label className="field"><span className="label">{kind==='duration'?'New duration (whole days, 0–365)':'Eligible assignee UUID (blank clears assignment)'}</span><input value={value} maxLength={kind==='duration'?3:36} onChange={e=>{setValue(e.target.value);setConfirmed(false);}}/></label>}
 <label className="field"><span className="label">Reason</span><textarea maxLength={1000} value={reason} onChange={e=>{setReason(e.target.value);setConfirmed(false);}}/></label>
 <label className="field"><span className="label">Clean amendment evidence document version UUID</span><input maxLength={36} value={doc} onChange={e=>{setDoc(e.target.value);setConfirmed(false);}}/></label>
 </fieldset>}
 <label className="checkbox"><input type="checkbox" checked={confirmed} disabled={busy||refreshing||(!pending&&!draft)} onChange={e=>setConfirmed(e.target.checked)}/>Confirm this proposal and its evidence</label>
 <button type="button" className="btn btn-primary" disabled={busy||refreshing||!confirmed||(!pending&&!draft)} onClick={()=>void submit()}>{pending?'Recover same proposal':'Submit proposal'}</button>
 </>}
 {error!==null&&<ErrorNote error={error}/>}
 {receipt&&<p role="status">Server receipt: {receipt}</p>}
 </section>;
}
function IncidentDecision({item,authorized,refreshing,onDone}:{item:Projection['incidents'][number];authorized:boolean;refreshing:boolean;onDone:()=>Promise<void>}){
 const choices=incidentActions(item.status,item.kind,authorized),[action,setAction]=useState<IncidentAction|null>(null),[reason,setReason]=useState(''),[confirmed,setConfirmed]=useState(false),[busy,setBusy]=useState(false),[error,setError]=useState<unknown>(null),[receipt,setReceipt]=useState<string|null>(null);
 const lock=useRef(false);const valid=action!==null&&choices.includes(action)&&reason.trim().length>0&&reason.trim().length<=1000;
 const submit=async()=>{if(lock.current||refreshing||!action||!valid||!confirmed)return;lock.current=true;setBusy(true);setError(null);try{const ensure=captureApiSession();const result=await decideIncident(item.id,{version:item.version,action,reason:reason.trim()});ensure();setReceipt(result.status);setConfirmed(false);await onDone();}catch(e){setError(e);}finally{lock.current=false;setBusy(false);}};
 if(!choices.length)return null;
 return <fieldset disabled={busy||refreshing||receipt!==null}><legend>Independent incident decision · version {item.version}</legend><p>Only an independently authorized reviewer may decide. The server rejects self-review; financial resolution is not available here.</p>
 {choices.map(v=><label className="checkbox" key={v}><input type="radio" checked={action===v} onChange={()=>{setAction(v);setConfirmed(false);}}/>{humanize(v)}</label>)}
 <label className="field"><span className="label">Decision reason</span><textarea value={reason} maxLength={1000} onChange={e=>{setReason(e.target.value);setConfirmed(false);}}/></label>
 <label className="checkbox"><input type="checkbox" checked={confirmed} disabled={!valid} onChange={e=>setConfirmed(e.target.checked)}/>Confirm independent decision</label>
 <button type="button" className="btn btn-primary" disabled={!valid||!confirmed} onClick={()=>void submit()}>Submit decision</button>{error!==null&&<ErrorNote error={error}/>} {receipt&&<Status value={receipt}/>}</fieldset>;
}
export function ShipmentAmendmentCommands({shipmentId,projection,refreshing}:{shipmentId:string;projection:Projection;refreshing:boolean}){
 const me=useMe(),qc=useQueryClient();
 const cap=useQuery({queryKey:['overrun-capabilities'],queryFn:overrun.capabilities,retry:false});
 const exec=useQuery({queryKey:['shipment-execution',shipmentId],queryFn:()=>operations.execution(shipmentId),retry:false});
 const refresh=async()=>{await Promise.all([qc.invalidateQueries({queryKey:['shipment-amendments',shipmentId]}),qc.invalidateQueries({queryKey:['shipment-execution',shipmentId]}),qc.invalidateQueries({queryKey:['shipment-expenses',shipmentId]})]);};
 const blocked=refreshing||cap.isFetching||exec.isFetching||!!cap.error||!!exec.error;
 const propose=cap.data?.operations===true&&!cap.error;
 const review=!cap.error&&(cap.data?.finance===true||me.permissions.includes('listing.approve'));
 return <>{propose&&exec.data&&!exec.error&&<ProposalForm key={me.id+':'+shipmentId} shipmentId={shipmentId} projection={projection} execution={exec.data} refreshing={blocked} owner={me.id} onDone={refresh}/>}
 {propose&&<IncidentProposal key={me.id+':'+shipmentId} shipmentId={shipmentId} owner={me.id} refreshing={blocked} onDone={refresh}/>}
 {(me.permissions.includes('listing.approve')||cap.data?.finance===true)&&!cap.error&&<section aria-label="Amendment review"><h3>Amendment decisions</h3>{projection.items.map(item=><AmendmentDecision key={item.id+':'+item.version} item={item} actorId={me.id} reviewer={me.permissions.includes('listing.approve')} finance={cap.data?.finance===true&&me.permissions.includes('treasury.manage')} gate={projection.executionEnabled} planRevision={projection.planRevision} refreshing={blocked} onDone={refresh}/>)}</section>}
 {review&&projection.incidents.some(i=>incidentActions(i.status,i.kind,true).length>0)&&<section aria-label="Incident decisions"><h3>Incident review</h3>{projection.incidents.map(i=><div key={i.id+':'+i.version}><p>{humanize(i.kind)} · {i.reason}</p><IncidentDecision item={i} authorized={review} refreshing={blocked} onDone={refresh}/></div>)}</section>}</>;
}
