import {useId,useRef,useState} from 'react';
import {useQuery,useQueryClient} from '@tanstack/react-query';
import {useMe} from '../auth/auth';
import {captureApiSession} from '../api/client';
import {overrun} from '../api/overrun';
import {matchingEffectivePlan,operations} from '../api/operations';
import {readShipmentAmendments} from '../api/amendmentRead';
import {buildIntent,decodeIntent,submitAmendment,incidentActions,decideIncident,type Intent,type ProposalKind,type IncidentAction,type AddedStep} from '../api/amendmentCommands';
import {draftKey,isDraftOwner} from '../lib/draftStorage';
import {ErrorNote,Status} from './ui';
import {humanize,usd} from '../lib/format';
import {AmendmentDecision} from './AmendmentDecision';
import {IncidentProposal} from './IncidentProposal';
import {ResalePreflight} from './ResalePreflight';
import {OperationsEvidenceInput} from './OperationsEvidenceInput';
import {readStepAssignees} from '../api/stepOperations';

type Projection=Awaited<ReturnType<typeof readShipmentAmendments>>;
type Execution=Awaited<ReturnType<typeof operations.execution>>;
function recover(owner:string,key:string,shipmentId:string):{intent:Intent|null;invalid:boolean}{
 try{if(!isDraftOwner(sessionStorage,owner))return {intent:null,invalid:true};const raw=sessionStorage.getItem(key);return {intent:raw===null?null:decodeIntent(JSON.parse(raw),shipmentId),invalid:false};}catch{return {intent:null,invalid:true};}
}
function ProposalForm({shipmentId,projection,execution,refreshing,owner,onDone}:{shipmentId:string;projection:Projection;execution:Execution;refreshing:boolean;owner:string;onDone:()=>Promise<void>}){
 const changeLabelId=useId();
 const storageKey=draftKey(owner,'amendment-intent:'+shipmentId);
 const [restored]=useState(()=>recover(owner,storageKey,shipmentId));
 const [pending,setPending]=useState<Intent|null>(restored.intent),[stepId,setStepId]=useState(''),[kind,setKind]=useState<ProposalKind>('duration'),[value,setValue]=useState(''),[reason,setReason]=useState(''),[doc,setDoc]=useState(''),[confirmed,setConfirmed]=useState<string|null>(null),[busy,setBusy]=useState(false),[error,setError]=useState<unknown>(null),[receipt,setReceipt]=useState<string|null>(null);
 const [addedId,setAddedId]=useState(''),[addedName,setAddedName]=useState(''),[addedOwner,setAddedOwner]=useState<AddedStep['ownerKind']>('operations'),[addedDuration,setAddedDuration]=useState(''),[addedStage,setAddedStage]=useState(''),[addedCost,setAddedCost]=useState(''),[addedVerification,setAddedVerification]=useState(false),[addedDocuments,setAddedDocuments]=useState('');
 const lock=useRef(false);
 const coherent=matchingEffectivePlan(execution,projection);
 const candidates=coherent?projection.plan.filter(s=>execution.steps.some(x=>x.id===s.id&&x.status==='pending')):[];
 const evidenceChoices=[...new Set(projection.items.map(item=>item.evidenceId))];
 const step=candidates.find(s=>s.id===stepId);
 const [assigneeAfter,setAssigneeAfter]=useState<string|undefined>();
 const assigneeQuery=useQuery({queryKey:['step-assignees',owner,shipmentId,stepId,projection.planRevision,execution.version,assigneeAfter],queryFn:()=>readStepAssignees({shipmentId,stepId,planRevision:projection.planRevision,executionVersion:execution.version},assigneeAfter),enabled:kind==='assigned_user'&&!!step&&coherent&&!refreshing&&!pending,retry:false});
 const assignees=assigneeQuery.isSuccess&&!assigneeQuery.isFetching&&!assigneeQuery.error&&assigneeQuery.data.ownerKind===step?.owner&&assigneeQuery.data.currentAssignee===step?.assignee?assigneeQuery.data:undefined;
 const assignmentValid=kind!=='assigned_user'||!!assignees&&(value==='__clear__'?assignees.canClear:assignees.items.some(x=>x.id===value));
 let draft:Intent|null=null;
 const proposedValue:AddedStep|string=kind==='add'?{id:addedId,name:addedName.trim(),ownerKind:addedOwner,durationDays:/^\d{1,3}$/.test(addedDuration)?Number(addedDuration):NaN,stage:/^[1-5]$/.test(addedStage)?Number(addedStage):NaN,costCents:addedCost.trim(),verificationRequired:addedVerification,requiredDocuments:addedDocuments.split('\n').map(x=>x.trim()).filter(Boolean)}:value==='__clear__'&&kind==='assigned_user'?'':value;
 if(step&&coherent&&!refreshing&&assignmentValid){try{draft=buildIntent(shipmentId,'01900000-0000-7000-8000-000000000001',step.id,projection.planRevision,execution.version,kind,proposedValue,reason,doc);if(kind==='duration'&&draft.body.value===step.duration||kind==='assigned_user'&&draft.body.value===step.assignee||kind==='owner'&&(draft.body.value===step.owner||step.assignee!==null)||kind==='cost'&&draft.body.value===step.costCents||kind==='reorder'&&!candidates.some(x=>x.id!==step.id&&x.sequence===draft?.body.value))draft=null;}catch{/* incomplete */}}
 const fingerprint=pending?JSON.stringify(pending):draft?JSON.stringify(draft):null;
 const submit=async()=>{
  if(lock.current||!fingerprint||confirmed!==fingerprint||refreshing||restored.invalid||(!pending&&!draft))return;
  lock.current=true;setBusy(true);setError(null);
  try{
   if(!isDraftOwner(sessionStorage,owner))throw Error('Staff session changed');
   const ensureSession=captureApiSession();
   const intent=pending??{...draft!,key:crypto.randomUUID()};
   sessionStorage.setItem(storageKey,JSON.stringify(intent));setPending(intent);
   const result=await submitAmendment(intent);ensureSession();
   if(!isDraftOwner(sessionStorage,owner))throw Error('Staff session changed');
   sessionStorage.removeItem(storageKey);setPending(null);setConfirmed(null);setReceipt(result.id+' · '+result.status);setStepId('');setReason('');setDoc('');setValue('');
   await onDone();
  }catch(e){setError(e);}finally{lock.current=false;setBusy(false);}
 };
 return <section aria-label="Amendment proposal"><h3>Propose a Step change</h3>
 <p>Only pending Steps can be proposed. The server checks revision, evidence, authorization and current commitments. A proposal does not change the approved plan. Skip may change cost and requires the existing reviewer and finance process.</p>
 {restored.invalid?<p role="alert">Saved proposal or staff session cannot be verified. Submission blocked; reconcile the previous request first.</p>:<>
 {pending?<div><p>Recover the exact saved proposal. No new key is created.</p><p>Step {pending.body.stepId} · {humanize(pending.body.kind)} · Value {pending.body.value===null?'None / clear':JSON.stringify(pending.body.value)} · Plan {pending.body.planRevision} · Execution {pending.body.executionVersion}</p><p>Reason: {pending.body.reason} · Evidence: {pending.body.documentVersionId}</p></div>:<fieldset disabled={busy||refreshing}>
 <legend>Proposal details</legend>
 {!coherent&&<p role="alert">Effective plan and execution projections disagree. Refresh before creating a new proposal.</p>}
 <label className="field"><span className="label">Pending Step</span><select value={stepId} onChange={e=>{setStepId(e.target.value);setValue('');setAssigneeAfter(undefined);setConfirmed(null);}}><option value="">Choose Step</option>{candidates.map(s=><option key={s.id} value={s.id}>{s.sequence}. {s.name}</option>)}</select></label>
 {step&&<p>Current: {step.duration} days · {usd(step.costCents)} · Assignee {step.assignee??'Unassigned'}</p>}
 <label className="field"><span className="label" id={changeLabelId}>Change</span><select aria-labelledby={changeLabelId} value={kind} onChange={e=>{const next=e.target.value as ProposalKind;setKind(next);setValue('');setAssigneeAfter(undefined);setConfirmed(null);if(next==='add'){setAddedId(crypto.randomUUID());setAddedName('');setAddedOwner('operations');setAddedDuration('');setAddedStage('');setAddedCost('');setAddedVerification(false);setAddedDocuments('');}}}>{(['duration','owner','assigned_user','cost','stage','reorder','add','remove','skip'] as const).map(k=><option key={k} value={k}>{humanize(k)}</option>)}</select></label>
 {kind==='assigned_user'?<fieldset><legend>Eligible assignee</legend>{assigneeQuery.error&&<ErrorNote error={assigneeQuery.error}/>}<label className="field">Current eligible assignees<select value={value} disabled={!assignees} onChange={e=>{setValue(e.target.value);setConfirmed(null);}}><option value="">Choose eligible assignee</option>{assignees?.canClear&&<option value="__clear__">Clear assignment</option>}{assignees?.items.filter(x=>x.id!==step?.assignee).map(x=><option key={x.id} value={x.id}>{x.displayName??x.id}</option>)}</select></label><button type="button" className="btn btn-secondary" disabled={!assigneeAfter} onClick={()=>{setAssigneeAfter(undefined);setValue('');setConfirmed(null);}}>First page</button>{' '}<button type="button" className="btn btn-secondary" disabled={!assignees?.hasMore} onClick={()=>{setAssigneeAfter(assignees?.items.at(-1)?.id);setValue('');setConfirmed(null);}}>Next page</button><p>Eligibility is checked again by the server when a proposal is submitted and applied.</p></fieldset>:kind==='owner'?<label className="field">New responsible role<select value={value} onChange={e=>{setValue(e.target.value);setConfirmed(null);}}><option value="">Choose role</option><option value="manager">Manager</option><option value="operations">Operations</option></select></label>:kind==='reorder'?<label className="field">Swap with pending Step<select value={value} onChange={e=>{setValue(e.target.value);setConfirmed(null);}}><option value="">Choose Step</option>{candidates.filter(x=>x.id!==stepId).map(x=><option key={x.id} value={x.sequence}>{x.sequence}. {x.name}</option>)}</select></label>:kind==='stage'?<label className="field">New stage<select value={value} onChange={e=>{setValue(e.target.value);setConfirmed(null);}}><option value="">Choose stage</option>{[1,2,3,4,5].map(x=><option key={x} value={x}>Stage {x}</option>)}</select></label>:kind==='add'?<fieldset><legend>New Step after selected Step</legend>
 <label className="field">Name<input maxLength={200} value={addedName} onChange={e=>{setAddedName(e.target.value);setConfirmed(null);}}/></label>
 <label className="field">Responsible role<select value={addedOwner} onChange={e=>{setAddedOwner(e.target.value as AddedStep['ownerKind']);setConfirmed(null);}}><option value="operations">Operations</option><option value="manager">Manager</option></select></label>
 <label className="field">Duration in days (0–365)<input inputMode="numeric" maxLength={3} value={addedDuration} onChange={e=>{setAddedDuration(e.target.value);setConfirmed(null);}}/></label>
 <label className="field">Stage<select value={addedStage} onChange={e=>{setAddedStage(e.target.value);setConfirmed(null);}}><option value="">Choose stage</option>{[1,2,3,4,5].map(x=><option key={x} value={x}>Stage {x}</option>)}</select></label>
 <label className="field">Cost in integer cents<input inputMode="numeric" maxLength={10} value={addedCost} onChange={e=>{setAddedCost(e.target.value);setConfirmed(null);}}/></label>
 <label className="checkbox"><input type="checkbox" checked={addedVerification} onChange={e=>{setAddedVerification(e.target.checked);setConfirmed(null);}}/>Verification required</label>
 <label className="field">Required document types (one per line, maximum 20)<textarea maxLength={2020} value={addedDocuments} onChange={e=>{setAddedDocuments(e.target.value);setConfirmed(null);}}/></label></fieldset>:kind!=='skip'&&kind!=='remove'&&<label className="field"><span className="label">{kind==='duration'?'New duration (whole days, 0–365)':kind==='cost'?'New cost in integer cents':'Eligible assignee UUID (blank clears assignment)'}</span><input value={value} maxLength={kind==='duration'?3:kind==='cost'?10:36} onChange={e=>{setValue(e.target.value);setConfirmed(null);}}/></label>}
 <label className="field"><span className="label">Reason</span><textarea maxLength={1000} value={reason} onChange={e=>{setReason(e.target.value);setConfirmed(null);}}/></label>
 {evidenceChoices.length>0&&<label className="field">Previously recorded amendment evidence on this page<select value={evidenceChoices.includes(doc)?doc:''} onChange={e=>{setDoc(e.target.value);setConfirmed(null);}}><option value="">Choose an evidence reference</option>{evidenceChoices.map(id=><option key={id} value={id}>{id}</option>)}</select><span className="muted">The server rechecks current clean status and shipment scope when the proposal is submitted.</span></label>}
 <OperationsEvidenceInput shipmentId={shipmentId} kind="amendment_evidence" value={doc} disabled={busy||refreshing||!coherent} onChange={v=>{setDoc(v);setConfirmed(null);}}/>
 </fieldset>}
 <label className="checkbox"><input type="checkbox" checked={!!fingerprint&&confirmed===fingerprint} disabled={busy||refreshing||!fingerprint} onChange={e=>setConfirmed(e.target.checked?fingerprint:null)}/>Confirm this proposal and its evidence</label>
 <button type="button" className="btn btn-primary" disabled={busy||refreshing||!fingerprint||confirmed!==fingerprint} onClick={()=>void submit()}>{pending?'Recover same proposal':'Submit proposal'}</button>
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
 {propose&&projection.incidents.filter(i=>i.outcome==='resale'&&['reported','reviewed'].includes(i.status)).map(i=><ResalePreflight key={me.id+':'+i.id+':'+i.version} incidentId={i.id} version={i.version} refreshing={blocked}/>)}
 {review&&projection.incidents.some(i=>incidentActions(i.status,i.kind,true).length>0)&&<section aria-label="Incident decisions"><h3>Incident review</h3>{projection.incidents.map(i=><div key={i.id+':'+i.version}><p>{humanize(i.kind)} · {i.reason}</p><IncidentDecision item={i} authorized={review} refreshing={blocked} onDone={refresh}/></div>)}</section>}</>;
}
