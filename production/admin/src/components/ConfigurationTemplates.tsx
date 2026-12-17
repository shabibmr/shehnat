import {useRef,useState} from 'react';
import {useQuery,useQueryClient} from '@tanstack/react-query';
import {useMe} from '../auth/auth';
import {configurationCatalogue,type CatalogueKind} from '../api/configuration';
import {templateOptions,templateSnapshot,saveTemplateDraft,reconcileTemplateDraft} from '../api/configuration-templates';
import {captureApiSession} from '../api/client';
import {prepareTemplateDraft,validateTemplateOptions,type TemplateDraft,type TemplateSnapshot,type TemplateItem,type TemplateOptions} from '../lib/configuration-template-draft';
import {loadTemplateIntent,saveTemplateIntent,clearTemplateIntent} from '../lib/template-recovery';
import {Card,Empty,ErrorNote,Loading,Status} from './ui';
type Kind='workflow'|'step';
const label=(kind:Kind)=>kind==='workflow'?'Approval workflow':'Shipment Step template';
const catalogueKind=(kind:Kind):CatalogueKind=>kind==='workflow'?'approval-workflows':'step-templates';
const placeholder='00000000-0000-4000-8000-000000000000';
const pairKey=(role:string,permission:string)=>role+':'+permission;
function newItem(kind:Kind,sequence:number):TemplateItem{
 return kind==='workflow'?{sequence,name:'',roleId:'',permissionId:'',requiredApprovals:1,makerChecker:true,allowOwnerOverride:false}:{sequence,name:'',plannedDurationDays:0,stageId:null,verificationRequired:false};
}
function DraftEditor({ownerId,kind,base,recovered,options,optionsReady,onClose,onSaved}:{ownerId:string;kind:Kind;base:TemplateSnapshot|null;recovered:TemplateDraft|null;options:TemplateOptions|undefined;optionsReady:boolean;onClose:()=>void;onSaved:()=>void}){
 const [code,setCode]=useState(recovered?.code??base?.code??''),[name,setName]=useState(recovered?.name??base?.name??''),[subject,setSubject]=useState(recovered?.subjectType??base?.subjectType??''),[items,setItems]=useState<TemplateItem[]>(recovered?.items??base?.items??[newItem(kind,1)]),[reason,setReason]=useState(recovered?.reason??'');
 const [pending,setPending]=useState<TemplateDraft|null>(recovered),[receipt,setReceipt]=useState<TemplateSnapshot|null>(null),[error,setError]=useState<unknown>(null),[busy,setBusy]=useState(false),[notObserved,setNotObserved]=useState(false);
 const lock=useRef(false);
 const frozen=pending!==null||receipt!==null||busy;
 const replace=(i:number,item:TemplateItem)=>setItems(old=>old.map((v,j)=>j===i?item:v));
 const reorder=(i:number,delta:number)=>setItems(old=>{const next=[...old],target=i+delta,a=next[i],b=next[target];if(!a||!b)return old;next[i]=b;next[target]=a;return next.map((v,j)=>({...v,sequence:j+1}));});
 let draft:TemplateDraft|null=null;
 try{if(options&&optionsReady)draft=validateTemplateOptions(prepareTemplateDraft({requestId:placeholder,kind,code,name,subjectType:kind==='workflow'?subject:null,expected:base,items:items.map((v,i)=>({...v,sequence:i+1})),reason}),options);}catch{/* Invalid editor input; no command. */}
 async function send(checkOnly=false){
  if(lock.current||receipt||(checkOnly&&!pending))return;
  const command=pending??(draft?{...draft,requestId:crypto.randomUUID()}:null);if(!command)return;
  lock.current=true;setBusy(true);setError(null);setNotObserved(false);
  const session=captureApiSession();
  try{
   session();const retained=saveTemplateIntent(sessionStorage,ownerId,command);setPending(retained);
   const outcome=checkOnly?await reconcileTemplateDraft(retained):{state:'recorded' as const,receipt:await saveTemplateDraft(retained)};
   session();if(outcome.state==='not_observed'){setNotObserved(true);return;}
   setReceipt(clearTemplateIntent(sessionStorage,ownerId,retained,outcome.receipt));onSaved();
  }catch(e){setError(e);}finally{lock.current=false;setBusy(false);}
 }
 return <Card title={label(kind)+' draft editor'}>
  <p>{base?'Source: '+base.code+' revision '+base.revision+' ('+base.status+').':'Create a separate template code.'} Every save creates a new draft revision. Existing versions remain unchanged; publication is unavailable.</p>
  <label className="field"><span className="label">Code</span><input value={code} onChange={e=>setCode(e.target.value)} disabled={frozen||base!==null} maxLength={80}/></label>
  <label className="field"><span className="label">Name</span><input value={name} onChange={e=>setName(e.target.value)} disabled={frozen} maxLength={150}/></label>
  {kind==='workflow'&&<label className="field"><span className="label">Workflow subject</span><select value={subject} onChange={e=>setSubject(e.target.value)} disabled={frozen||base!==null||!optionsReady}><option value="">Select subject</option>{subject&&!options?.subjects.includes(subject)&&<option value={subject}>{subject} (recorded)</option>}{options?.subjects.map(v=><option key={v} value={v}>{v}</option>)}</select></label>}
  {items.map((item,i)=><fieldset className="field" key={i} disabled={frozen}>
   <legend className="label">{kind==='workflow'?'Approval stage':'Step'} {i+1}</legend>
   <label className="field"><span className="label">Name</span><input value={item.name} maxLength={150} onChange={e=>replace(i,{...item,name:e.target.value})}/></label>
   {'roleId' in item&&item.roleId!==undefined?<>
    <label className="field"><span className="label">Role and permission</span><select disabled={!optionsReady} value={pairKey(item.roleId,item.permissionId)} onChange={e=>{const pair=options?.rolePermissions.find(p=>pairKey(p.roleId,p.permissionId)===e.target.value);replace(i,{...item,roleId:pair?.roleId??'',permissionId:pair?.permissionId??''});}}>
     <option value=":">Select role and permission</option>
     {item.roleId&&!options?.rolePermissions.some(p=>p.roleId===item.roleId&&p.permissionId===item.permissionId)&&<option value={pairKey(item.roleId,item.permissionId)}>Recorded pair — unavailable</option>}
     {options?.rolePermissions.map(p=><option key={pairKey(p.roleId,p.permissionId)} value={pairKey(p.roleId,p.permissionId)}>{p.roleName} — {p.permissionName}</option>)}
    </select></label>
    <label className="field"><span className="label">Required approvals</span><input type="number" min={1} max={20} step={1} value={Number.isFinite(item.requiredApprovals)?item.requiredApprovals:''} onChange={e=>replace(i,{...item,requiredApprovals:e.target.valueAsNumber})}/></label>
    <label><input type="checkbox" checked={item.makerChecker} disabled={item.makerChecker} onChange={()=>replace(i,{...item,makerChecker:true})}/> Require maker-checker separation</label>
    <label><input type="checkbox" checked={item.allowOwnerOverride} onChange={e=>replace(i,{...item,allowOwnerOverride:e.target.checked})}/> Record owner override setting (draft only)</label>
   </>:item.plannedDurationDays!==undefined?<>
    <label className="field"><span className="label">Planned duration (days)</span><input type="number" min={0} max={2147483647} step={1} value={Number.isFinite(item.plannedDurationDays)?item.plannedDurationDays:''} onChange={e=>replace(i,{...item,plannedDurationDays:e.target.valueAsNumber})}/></label>
    <label className="field"><span className="label">Shipment Stage</span><select disabled={!optionsReady} value={item.stageId??''} onChange={e=>replace(i,{...item,stageId:e.target.value||null})}><option value="">No Stage relationship</option>{item.stageId&&!options?.stages.some(s=>s.id===item.stageId)&&<option value={item.stageId}>Recorded Stage — unavailable</option>}{options?.stages.map(s=><option key={s.id} value={s.id}>{s.number} — {s.name}</option>)}</select></label>
    <label><input type="checkbox" checked={item.verificationRequired} onChange={e=>replace(i,{...item,verificationRequired:e.target.checked})}/> Verification required</label>
   </>:<p role="alert">Invalid item type.</p>}
   <div><button type="button" className="btn btn-secondary btn-sm" disabled={frozen||i===0} onClick={()=>reorder(i,-1)}>Move up</button>{' '}<button type="button" className="btn btn-secondary btn-sm" disabled={frozen||i===items.length-1} onClick={()=>reorder(i,1)}>Move down</button>{' '}<button type="button" className="btn btn-secondary btn-sm" disabled={frozen||items.length===1} onClick={()=>setItems(old=>old.filter((_,j)=>j!==i).map((v,j)=>({...v,sequence:j+1})))}>Remove</button></div>
  </fieldset>)}
  <button type="button" className="btn btn-secondary" disabled={frozen||items.length>=100} onClick={()=>setItems(old=>[...old,newItem(kind,old.length+1)])}>Add {kind==='workflow'?'approval stage':'Step'}</button>
  <label className="field"><span className="label">Reason (required)</span><textarea value={reason} maxLength={1000} disabled={frozen} onChange={e=>setReason(e.target.value)}/></label>
  {!pending&&!receipt&&!draft&&<p className="muted">Select valid current options, complete required fields and make a change before saving.</p>}
  {pending&&!receipt&&<p role="status">Pending request {pending.requestId}. Retry the exact command only. It is retained across reloads of this tab; sign-out clears private storage, not server records.</p>}
  {notObserved&&<p role="status">No committed receipt was observed. The request may still be in progress. Keep the original request; this check did not create a draft.</p>}
  {pending&&!receipt&&<button type="button" className="btn btn-secondary" disabled={busy} onClick={()=>void send(true)}>Check recorded outcome</button>}
  {error!=null&&<ErrorNote error={error}/>}
  {receipt?<><p role="status">Recorded {receipt.code} revision {receipt.revision} as a draft. Not published.</p><button type="button" className="btn btn-secondary" onClick={onClose}>Close editor</button></>:<><button type="button" className="btn btn-primary" disabled={busy||(!pending&&!draft)} onClick={()=>void send()}>{busy?'Saving…':pending?'Retry identical request':'Confirm and save new draft'}</button>{' '}<button type="button" className="btn btn-secondary" disabled={frozen} onClick={onClose}>Cancel</button></>}
 </Card>;
}
function Workspace({ownerId}:{ownerId:string}){
 const [recovery,setRecovery]=useState<{pending:TemplateDraft|null;blocked:boolean}>(()=>{try{return {pending:loadTemplateIntent(sessionStorage,ownerId),blocked:false};}catch{return {pending:null,blocked:true};}});
 const [kind,setKind]=useState<Kind>(recovery.pending?.kind??'workflow'),[offset,setOffset]=useState(0),[selected,setSelected]=useState<string|null>(null),[editor,setEditor]=useState<{kind:Kind;base:TemplateSnapshot|null}|null>(recovery.pending?{kind:recovery.pending.kind,base:recovery.pending.expected}:null);
 const qc=useQueryClient();
 const catalog=useQuery({queryKey:['configuration-catalogue',ownerId,catalogueKind(kind),offset],queryFn:()=>configurationCatalogue(catalogueKind(kind),offset),retry:false,gcTime:0});
 const options=useQuery({queryKey:['configuration-template-options',ownerId],queryFn:templateOptions,retry:false,gcTime:0});
 const detail=useQuery({queryKey:['configuration-template-detail',ownerId,kind,selected],queryFn:()=>{if(!selected)throw Error('Select a template');return templateSnapshot(kind,selected);},enabled:selected!==null,retry:false,gcTime:0});
 const reset=()=>{setEditor(null);setRecovery({pending:null,blocked:false});setSelected(null);};
 const saved=()=>{void qc.invalidateQueries({queryKey:['configuration-catalogue',ownerId]});void qc.invalidateQueries({queryKey:['configuration-template-detail',ownerId]});void qc.invalidateQueries({queryKey:['configuration-template-options',ownerId]});};
 const locked=editor!==null||recovery.blocked;
 return <>
  <Card title="Workflow and Step draft management">
   <p>Inspect recorded revisions and create new drafts using current role, permission and Stage choices. No publication or operational execution command is available.</p>
   {recovery.blocked&&<p role="alert">Stored template request is invalid or unavailable. Reconcile any prior request before creating another draft.</p>}
   <label className="field"><span className="label">Template type</span><select value={kind} disabled={locked} onChange={e=>{setKind(e.target.value==='step'?'step':'workflow');setOffset(0);setSelected(null);}}><option value="workflow">Approval workflow</option><option value="step">Shipment Step template</option></select></label>
   {options.isPending?<Loading label="Loading editor options"/>:options.error?<ErrorNote error={options.error}/>:null}
   <button type="button" className="btn btn-secondary" disabled={locked||!options.isSuccess||options.isFetching} onClick={()=>setEditor({kind,base:null})}>Create new template draft</button>
   {catalog.isPending?<Loading/>:catalog.error?<ErrorNote error={catalog.error}/>:<>
    {catalog.data.items.length===0?<Empty>No versions on this page.</Empty>:<div className="table-wrap"><table className="table"><thead><tr><th scope="col">Name / code</th><th scope="col">Revision</th><th scope="col">Status</th><th scope="col">Action</th></tr></thead><tbody>{catalog.data.items.map(v=><tr key={v.id}><td>{v.name}<div className="muted">{v.code}</div></td><td>{v.revision}</td><td><Status value={v.status}/></td><td><button type="button" className="btn btn-secondary btn-sm" disabled={locked} onClick={()=>setSelected(v.id)}>Inspect</button></td></tr>)}</tbody></table></div>}
    <button type="button" className="btn btn-secondary" disabled={locked||offset===0||catalog.isFetching} onClick={()=>{setOffset(o=>Math.max(0,o-100));setSelected(null);}}>Previous</button>{' '}<button type="button" className="btn btn-secondary" disabled={locked||!catalog.data.hasMore||offset>=100000||catalog.isFetching} onClick={()=>{setOffset(o=>o+100);setSelected(null);}}>Next</button>
   </>}
  </Card>
  {selected&&<Card title="Recorded template revision">{detail.isPending?<Loading/>:detail.error?<ErrorNote error={detail.error}/>:detail.data&&<>
   <p>{detail.data.name} · {detail.data.code} · revision {detail.data.revision} · {detail.data.status}</p>
   <ol>{detail.data.items.map(item=><li key={item.sequence}>{item.name}{'roleId' in item&&item.roleId!==undefined?<span> — {options.data?.rolePermissions.find(p=>p.roleId===item.roleId&&p.permissionId===item.permissionId)?.roleName??item.roleId}, {options.data?.rolePermissions.find(p=>p.roleId===item.roleId&&p.permissionId===item.permissionId)?.permissionName??item.permissionId}, {item.requiredApprovals} approvals, maker-checker {item.makerChecker?'required':'not recorded as required'}</span>:<span> — {item.plannedDurationDays} days, Stage {options.data?.stages.find(s=>s.id===item.stageId)?.name??item.stageId??'none'}, verification {item.verificationRequired?'required':'not required'}</span>}</li>)}</ol>
   <button type="button" className="btn btn-secondary" disabled={locked||!options.isSuccess||options.isFetching||detail.isFetching} onClick={()=>{if(detail.data)setEditor({kind,base:detail.data});}}>Prepare new revision from this snapshot</button>
   <p className="muted">Only the latest revision of this code can be used as a save baseline. The server rejects stale snapshots.</p>
  </>}</Card>}
  {editor&&!recovery.blocked&&<DraftEditor key={editor.kind+':'+(editor.base?.id??'new')} ownerId={ownerId} kind={editor.kind} base={editor.base} recovered={recovery.pending} options={options.data} optionsReady={options.isSuccess&&!options.isFetching} onClose={reset} onSaved={saved}/>}
 </>;
}
export function ConfigurationTemplates(){const me=useMe();return <Workspace key={me.id} ownerId={me.id}/>;}
