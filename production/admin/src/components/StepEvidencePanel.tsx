import {useEffect,useRef,useState} from 'react';
import {useQuery} from '@tanstack/react-query';
import {captureApiSession} from '../api/client';
import {decodeSavedStepUpload,readStepEvidence,sameStepUpload,uploadStepEvidence,type SavedStepUpload,type StepScope} from '../api/stepOperations';
import {evidenceMime} from '../api/operationsEvidence';
import {draftKey,isDraftOwner} from '../lib/draftStorage';
import {ErrorNote} from './ui';

type Pending={kind:string;key:string;file:File|null;saved?:SavedStepUpload};
function recover(owner:string,key:string,scope:StepScope):{pending:Pending|null;invalid:boolean}{
 try{
  if(!isDraftOwner(sessionStorage,owner))return {pending:null,invalid:true};
  const raw=sessionStorage.getItem(key);
  if(raw===null)return {pending:null,invalid:false};
  const saved=decodeSavedStepUpload(JSON.parse(raw),scope);
  return {pending:{kind:saved.documentType,key:saved.requestKey,file:null,saved},invalid:false};
 }catch{return {pending:null,invalid:true}}
}
export function StepEvidencePanel({scope,owner,disabled,onSelect,onBusy}:{scope:StepScope;owner:string;disabled:boolean;onSelect:(kind:string,id:string)=>void;onBusy:(busy:boolean)=>void}){
 const storageKey=draftKey(owner,'step-evidence:'+scope.shipmentId+':'+scope.stepId+':'+scope.planRevision+':'+scope.executionVersion);
 const [restored]=useState(()=>recover(owner,storageKey,scope));
 const [after,setAfter]=useState<string|undefined>(),[kind,setKind]=useState(restored.pending?.kind??''),[pending,setPending]=useState<Pending|null>(restored.pending),[busy,setBusy]=useState(false),[error,setError]=useState<unknown>(null);
 const lock=useRef(false),active=useRef(true),input=useRef<HTMLInputElement>(null);
 useEffect(()=>{active.current=true;return()=>{active.current=false;}},[]);
 const q=useQuery({queryKey:['step-evidence',owner,scope,after],queryFn:()=>readStepEvidence(scope,after),retry:false,enabled:!disabled});
 const current=q.isSuccess&&!q.isFetching&&!q.error?q.data:undefined;
 const selectFile=(file:File|null)=>{
  if(lock.current||disabled||restored.invalid||!file||!current?.requirements.some(x=>x.documentType===kind))return;
  try{
   const mimeType=evidenceMime(file);
   if(pending?.saved&&(file.name!==pending.saved.filename||file.size!==pending.saved.size||mimeType!==pending.saved.mimeType))throw Error('Reselect the exact saved evidence file');
   setError(null);setPending(pending?{...pending,file}:{kind,key:crypto.randomUUID(),file});onSelect(kind,'');
  }catch(e){setError(e);if(input.current)input.current.value=''}
 };
 const upload=async()=>{
  if(lock.current||disabled||restored.invalid||!pending?.file||!current?.requirements.some(x=>x.documentType===pending.kind))return;
  lock.current=true;setBusy(true);onBusy(true);setError(null);
  const ensure=captureApiSession(),request=pending;
  try{
   const file=request.file;if(!file)throw Error('Reselect the saved evidence file');
   const result=await uploadStepEvidence(scope,request.kind,request.key,file,value=>{
    ensure();if(!active.current||!isDraftOwner(sessionStorage,owner))throw Error('Staff session or Step review changed');
    if(request.saved&&!sameStepUpload(request.saved,value))throw Error('Evidence recovery file changed');
    const raw=sessionStorage.getItem(storageKey);
    if(raw!==null&&!sameStepUpload(decodeSavedStepUpload(JSON.parse(raw),scope),value))throw Error('Another upload needs recovery');
    sessionStorage.setItem(storageKey,JSON.stringify(value));setPending({...request,saved:value});
   });
   ensure();
   if(active.current&&isDraftOwner(sessionStorage,owner)){
    sessionStorage.removeItem(storageKey);onSelect(request.kind,result.documentVersionId);setPending(null);if(input.current)input.current.value='';await q.refetch();
   }
  }catch(e){if(active.current)setError(e);}
  finally{lock.current=false;if(active.current)setBusy(false);onBusy(false);}
 };
 const clearLocalFile=()=>{if(lock.current)return;setError(null);setPending(prev=>prev?.saved?{...prev,file:null}:null);if(input.current)input.current.value='';};
 return <fieldset disabled={disabled||busy}><legend>Step-scoped evidence discovery and upload</legend>
 <p>Only current clean evidence for this Step is listed. Uploading does not complete a Step. On an uncertain response, reselect the identical file and recover the same request. Only a fingerprint and request metadata are saved for recovery, not file contents.</p>
 {restored.invalid&&<p role="alert">The saved upload or staff session cannot be verified. New uploads are blocked; review existing evidence.</p>}
 {q.error&&<ErrorNote error={q.error}/>}
 {current&&<><label className="field">Required document type<select value={kind} disabled={!!pending||restored.invalid} onChange={e=>setKind(e.target.value)}><option value="">Choose document type</option>{current.requirements.map(x=><option key={x.documentType} value={x.documentType}>{x.documentType}{x.required?' (required)':''}</option>)}</select></label>
 {current.items.map(x=><p key={x.documentVersionId}>{x.documentType} · {x.filename} <button type="button" className="btn btn-secondary" onClick={()=>onSelect(x.documentType,x.documentVersionId)}>Use clean evidence</button></p>)}
 <button type="button" className="btn btn-secondary" disabled={after===undefined} onClick={()=>setAfter(undefined)}>First page</button>{' '}<button type="button" className="btn btn-secondary" disabled={!current.hasMore} onClick={()=>setAfter(current.items.at(-1)?.documentVersionId)}>Next page</button>{' '}<button type="button" className="btn btn-secondary" onClick={()=>void q.refetch()}>Refresh evidence</button>
 <label className="field">Step evidence file<input type="file" ref={input} accept="application/pdf,image/jpeg,image/png" disabled={!kind||!!pending?.file||restored.invalid} onChange={e=>selectFile(e.target.files?.[0]??null)}/></label>
 {pending&&<p>Pending: {pending.file?.name??pending.saved?.filename} · {pending.kind}. {pending.file?'Reuse this exact request until reconciled.':'Reselect the saved file to recover.'}</p>}
 <button type="button" className="btn btn-secondary" disabled={!pending?.file||busy||restored.invalid} onClick={()=>void upload()}>{busy?'Scanning and uploading…':pending?.saved?'Recover same upload':'Upload and scan'}</button>
 {pending?.file&&<button type="button" className="btn btn-secondary" disabled={busy} onClick={clearLocalFile}>Clear local file</button>}
 </>}{error!==null&&<ErrorNote error={error}/>}
 </fieldset>;
}
