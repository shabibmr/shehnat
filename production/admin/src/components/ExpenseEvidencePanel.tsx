import {useEffect,useRef,useState} from 'react';
import {useQuery} from '@tanstack/react-query';
import {captureApiSession} from '../api/client';
import {readExpenseEvidence,uploadExpenseEvidence,decodeExpenseUploadIntent,sameExpenseUpload,type ExpenseUploadIntent} from '../api/expenseEvidence';
import {evidenceMime} from '../api/operationsEvidence';
import {draftKey,isDraftOwner} from '../lib/draftStorage';
import {ErrorNote} from './ui';

export function ExpenseEvidencePanel({shipmentId,owner,disabled,onSelect,onBusy}:{shipmentId:string;owner:string;disabled:boolean;onSelect:(id:string)=>void;onBusy:(busy:boolean)=>void}){
 const storageKey=draftKey(owner,'expense-evidence:'+shipmentId);
 const [restored]=useState(()=>{try{if(!isDraftOwner(sessionStorage,owner))return {saved:null,invalid:true};const raw=sessionStorage.getItem(storageKey);return {saved:raw===null?null:decodeExpenseUploadIntent(JSON.parse(raw),shipmentId),invalid:false}}catch{return {saved:null,invalid:true}}});
 const [saved,setSaved]=useState<ExpenseUploadIntent|null>(restored.saved),[file,setFile]=useState<File|null>(null),[after,setAfter]=useState<string|undefined>(),[busy,setBusy]=useState(false),[error,setError]=useState<unknown>(null);
 const lock=useRef(false),active=useRef(true),input=useRef<HTMLInputElement>(null);
 useEffect(()=>{active.current=true;return()=>{active.current=false}},[]);
 const q=useQuery({queryKey:['expense-evidence',owner,shipmentId,after],queryFn:()=>readExpenseEvidence(shipmentId,after),retry:false,enabled:!disabled});
 const current=q.isSuccess&&!q.isFetching&&!q.error?q.data:undefined;
 function select(next:File|null){
  if(lock.current||disabled||restored.invalid||!next)return;
  try{const mime=evidenceMime(next);if(saved&&(saved.filename!==next.name||saved.size!==next.size||saved.mimeType!==mime))throw Error('Reselect the exact saved expense evidence');setFile(next);setError(null);onSelect('')}
  catch(e){setError(e);if(input.current)input.current.value='';setFile(null)}
 }
 async function upload(){
  if(lock.current||disabled||restored.invalid||!file||!current)return;
  lock.current=true;setBusy(true);onBusy(true);setError(null);
  const ensure=captureApiSession(),key=saved?.requestKey??crypto.randomUUID();
  try{
   const result=await uploadExpenseEvidence(shipmentId,key,file,intent=>{
    ensure();if(!active.current||!isDraftOwner(sessionStorage,owner))throw Error('Staff session changed');
    const raw=sessionStorage.getItem(storageKey);
    if(raw!==null&&!sameExpenseUpload(decodeExpenseUploadIntent(JSON.parse(raw),shipmentId),intent))throw Error('Recover the identical saved expense file');
    sessionStorage.setItem(storageKey,JSON.stringify(intent));setSaved(intent);
   });
   ensure();if(active.current&&isDraftOwner(sessionStorage,owner)){
    sessionStorage.removeItem(storageKey);onSelect(result.documentVersionId);setSaved(null);setFile(null);if(input.current)input.current.value='';await q.refetch();
   }
  }catch(e){if(active.current)setError(e)}
  finally{lock.current=false;if(active.current)setBusy(false);onBusy(false)}
 }
 return <fieldset disabled={disabled||busy}><legend>Shipment-scoped expense evidence</legend>
 <p>Upload a scanned PDF, JPEG or PNG, or choose existing clean evidence recorded for this shipment. Uploading evidence does not approve an expense or move funds.</p>
 {restored.invalid&&<p role="alert">Saved evidence request or staff session cannot be verified. New uploads are blocked.</p>}
 {q.error&&<ErrorNote error={q.error}/>}
 {current&&<>
 {current.items.map(x=><p key={x.documentVersionId}>{x.filename} <button type="button" className="btn btn-secondary" onClick={()=>onSelect(x.documentVersionId)}>Use expense evidence</button></p>)}
 <button type="button" className="btn btn-secondary" disabled={!after} onClick={()=>setAfter(undefined)}>First evidence page</button>{' '}<button type="button" className="btn btn-secondary" disabled={!current.hasMore} onClick={()=>setAfter(current.items.at(-1)?.documentVersionId)}>Next evidence page</button>{' '}<button type="button" className="btn btn-secondary" onClick={()=>void q.refetch()}>Refresh expense evidence</button>
 {saved&&<p>Recover the identical saved file: {saved.filename}. Only request metadata and its fingerprint are retained.</p>}
 <label className="field">Expense evidence file<input type="file" ref={input} accept="application/pdf,image/jpeg,image/png" disabled={restored.invalid} onChange={e=>select(e.target.files?.[0]??null)}/></label>
 <button type="button" className="btn btn-secondary" disabled={!file||restored.invalid||busy} onClick={()=>void upload()}>{saved?'Recover same expense upload':'Upload and scan expense evidence'}</button>
 </>}{error!==null&&<ErrorNote error={error}/>}</fieldset>;
}
