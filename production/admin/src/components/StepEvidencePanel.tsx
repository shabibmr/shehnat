import {useEffect,useRef,useState} from 'react';
import {useQuery} from '@tanstack/react-query';
import {readStepEvidence,uploadStepEvidence,type StepScope} from '../api/stepOperations';
import {evidenceMime} from '../api/operationsEvidence';
import {ErrorNote} from './ui';

export function StepEvidencePanel({scope,disabled,onSelect,onBusy}:{scope:StepScope;disabled:boolean;onSelect:(kind:string,id:string)=>void;onBusy:(busy:boolean)=>void}){
 const [after,setAfter]=useState<string|undefined>(),[kind,setKind]=useState(''),[pending,setPending]=useState<{kind:string;key:string;file:File}|null>(null),[busy,setBusy]=useState(false),[error,setError]=useState<unknown>(null);
 const lock=useRef(false),active=useRef(true),input=useRef<HTMLInputElement>(null);
 useEffect(()=>{active.current=true;return()=>{active.current=false;}},[]);
 const q=useQuery({queryKey:['step-evidence',scope,after],queryFn:()=>readStepEvidence(scope,after),retry:false,enabled:!disabled});
 const current=q.isSuccess&&!q.isFetching&&!q.error?q.data:undefined;
 const selectFile=(file:File|null)=>{if(lock.current||pending||!file||!current?.requirements.some(x=>x.documentType===kind))return;try{evidenceMime(file);setError(null);setPending({kind,key:crypto.randomUUID(),file});onSelect(kind,'');}catch(e){setError(e)}};
 const upload=async()=>{if(lock.current||disabled||!pending||!current?.requirements.some(x=>x.documentType===pending.kind))return;
  lock.current=true;setBusy(true);onBusy(true);setError(null);
  try{const result=await uploadStepEvidence(scope,pending.kind,pending.key,pending.file);
   if(active.current){onSelect(pending.kind,result.documentVersionId);setPending(null);if(input.current)input.current.value='';await q.refetch();}}
  catch(e){if(active.current)setError(e);}
  finally{lock.current=false;if(active.current){setBusy(false);onBusy(false);}}
 };
 return <fieldset disabled={disabled||busy}><legend>Step-scoped evidence discovery and upload</legend>
 <p>Only current clean evidence for this Step is listed. A file upload does not complete a Step. After an uncertain response, retry the same file and request key or refresh discovery before choosing another file.</p>
 {q.error&&<ErrorNote error={q.error}/>}
 {current&&<><label className="field">Required document type<select value={kind} disabled={!!pending} onChange={e=>setKind(e.target.value)}><option value="">Choose document type</option>{current.requirements.map(x=><option key={x.documentType} value={x.documentType}>{x.documentType}{x.required?' (required)':''}</option>)}</select></label>
 {current.items.map(x=><p key={x.documentVersionId}>{x.documentType} · {x.filename} <button type="button" className="btn btn-secondary" disabled={!!pending} onClick={()=>onSelect(x.documentType,x.documentVersionId)}>Use clean evidence</button></p>)}
 <button type="button" className="btn btn-secondary" disabled={after===undefined||!!pending} onClick={()=>setAfter(undefined)}>First page</button>{' '}<button type="button" className="btn btn-secondary" disabled={!current.hasMore||!!pending} onClick={()=>setAfter(current.items.at(-1)?.documentVersionId)}>Next page</button>{' '}<button type="button" className="btn btn-secondary" onClick={()=>void q.refetch()}>Refresh evidence</button>
 <label className="field">Step evidence file<input type="file" ref={input} accept="application/pdf,image/jpeg,image/png" disabled={!kind||!!pending} onChange={e=>selectFile(e.target.files?.[0]??null)}/></label>
 {pending&&<p>Pending: {pending.file.name} · {pending.kind}. Reuse this exact request until reconciled.</p>}
 <button type="button" className="btn btn-secondary" disabled={!pending||busy} onClick={()=>void upload()}>{busy?'Scanning and uploading…':error&&pending?'Recover same upload':'Upload and scan'}</button>
 {pending&&<button type="button" className="btn btn-secondary" disabled={busy} onClick={()=>{setPending(null);setError(null);if(input.current)input.current.value='';}}>Clear local upload selection</button>}
 </>}{error!==null&&<ErrorNote error={error}/>}
 </fieldset>;
}
