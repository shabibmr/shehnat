import {useRef,useState} from 'react';
import {captureApiSession} from '../api/client';
import {buildIncidentIntent,decodeIncidentIntent,proposeIncident,type IncidentIntent,type IncidentKind,type Outcome} from '../api/incidentProposal';
import {draftKey,isDraftOwner} from '../lib/draftStorage';
import {humanize} from '../lib/format';
import {ErrorNote} from './ui';
import {OperationsEvidenceInput} from './OperationsEvidenceInput';
export function IncidentProposal({shipmentId,owner,refreshing,onDone}:{shipmentId:string;owner:string;refreshing:boolean;onDone:()=>Promise<void>}){
 const storageKey=draftKey(owner,'incident-intent:'+shipmentId);
 const [restored]=useState(()=>{try{if(!isDraftOwner(sessionStorage,owner))return {intent:null,invalid:true};const raw=sessionStorage.getItem(storageKey);return {intent:raw===null?null:decodeIncidentIntent(JSON.parse(raw),shipmentId),invalid:false};}catch{return {intent:null,invalid:true};}});
 const [pending,setPending]=useState<IncidentIntent|null>(restored.intent),[kind,setKind]=useState<IncidentKind>('delay'),[outcome,setOutcome]=useState<Outcome|undefined>(),[reason,setReason]=useState(''),[doc,setDoc]=useState(''),[confirmed,setConfirmed]=useState(false),[busy,setBusy]=useState(false),[error,setError]=useState<unknown>(null),[receipt,setReceipt]=useState<string|null>(null);
 const lock=useRef(false);
 let draft:IncidentIntent|null=null;
 try{draft=buildIncidentIntent(shipmentId,'01900000-0000-7000-8000-000000000001',kind,outcome,reason,doc);}catch{/* incomplete */}
 const intent=pending??draft;
 async function submit(){
  if(lock.current||refreshing||restored.invalid||!intent||!confirmed)return;
  lock.current=true;setBusy(true);setError(null);
  try{if(!isDraftOwner(sessionStorage,owner))throw Error('Staff session changed');
   const ensure=captureApiSession(),saved=pending??buildIncidentIntent(shipmentId,crypto.randomUUID(),kind,outcome,reason,doc);
   sessionStorage.setItem(storageKey,JSON.stringify(saved));setPending(saved);
   const r=await proposeIncident(saved);ensure();if(!isDraftOwner(sessionStorage,owner))throw Error('Staff session changed');
   sessionStorage.removeItem(storageKey);setPending(null);setConfirmed(false);setReceipt(r.id+' · '+r.status);setReason('');setDoc('');setKind('delay');setOutcome(undefined);await onDone();
  }catch(e){setError(e);}finally{lock.current=false;setBusy(false);}
 }
 return <section aria-label="Incident proposal"><h3>Report incident or propose resolution</h3><p>Reports are evidence-backed proposals only. A resale or write-off proposal does not authorize financial resolution. Independent review and server policy remain mandatory.</p>
 {restored.invalid?<p role="alert">Saved intent cannot be verified; reconcile it before submitting.</p>:<>
 {pending?<p>Recover same proposal: {humanize(pending.body.kind)} · {humanize(pending.body.proposedOutcome)} · {pending.body.reason} · Evidence {pending.body.documentVersionId}</p>:<fieldset disabled={busy||refreshing}><legend>Incident details</legend>
 <label className="field"><span className="label">Incident</span><select value={kind} onChange={e=>{setKind(e.target.value as IncidentKind);setOutcome(undefined);setConfirmed(false);}}>{(['delay','lost','seized','rejected','unpaid'] as const).map(v=><option key={v} value={v}>{humanize(v)}</option>)}</select></label>
 {kind!=='delay'&&<label className="field"><span className="label">Proposed resolution</span><select value={outcome??''} onChange={e=>{setOutcome(e.target.value?e.target.value as Outcome:undefined);setConfirmed(false);}}><option value="">Select</option><option value="write_off">Write-off proposal</option><option value="resale">Resale proposal</option></select></label>}
 <label className="field"><span className="label">Reason</span><textarea maxLength={1000} value={reason} onChange={e=>{setReason(e.target.value);setConfirmed(false);}}/></label>
 <OperationsEvidenceInput shipmentId={shipmentId} kind="incident_evidence" value={doc} disabled={busy||refreshing} onChange={v=>{setDoc(v);setConfirmed(false);}}/>
 </fieldset>}
 <label className="checkbox"><input type="checkbox" checked={confirmed} disabled={!intent||busy||refreshing} onChange={e=>setConfirmed(e.target.checked)}/>Confirm report and evidence</label>
 <button type="button" className="btn btn-primary" disabled={!intent||!confirmed||busy||refreshing} onClick={()=>void submit()}>{pending?'Recover original report':'Submit report'}</button></>}
 {error!==null&&<ErrorNote error={error}/>} {receipt&&<p role="status">Server receipt: {receipt}</p>}
 </section>;
}
