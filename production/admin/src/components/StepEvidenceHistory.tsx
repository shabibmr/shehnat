import {useEffect,useRef,useState} from 'react';
import {useQuery} from '@tanstack/react-query';
import {captureApiSession} from '../api/client';
import {lookupStepReceipt,readStepHistory,savedStepUploads,sameStepUpload,type SavedStepUpload} from '../api/stepOperations';
import {isDraftOwner} from '../lib/draftStorage';
import {ErrorNote,Loading} from './ui';
import {dateTime} from '../lib/format';

export function StepEvidenceHistory({shipmentId,owner,disabled}:{shipmentId:string;owner:string;disabled:boolean}){
 const [open,setOpen]=useState(false),[after,setAfter]=useState<string|undefined>(),[saved,setSaved]=useState<SavedStepUpload[]|null>(null),[receipt,setReceipt]=useState<Awaited<ReturnType<typeof lookupStepReceipt>>|null>(null),[busy,setBusy]=useState(false),[error,setError]=useState<unknown>(null);
 const active=useRef(true),lock=useRef(false);
 useEffect(()=>{active.current=true;return()=>{active.current=false}},[]);
 const q=useQuery({queryKey:['own-step-evidence-history',owner,shipmentId,after],queryFn:()=>readStepHistory(shipmentId,after),enabled:open&&!disabled,retry:false});
 const current=q.isSuccess&&!q.isFetching&&!q.error?q.data:undefined;
 function reloadSaved(){if(disabled||lock.current)return;setError(null);setReceipt(null);try{setSaved(savedStepUploads(sessionStorage,owner,shipmentId))}catch(e){setSaved(null);setError(e)}}
 async function recover(intent:SavedStepUpload){
  if(disabled||lock.current)return;lock.current=true;setBusy(true);setError(null);setReceipt(null);
  const ensure=captureApiSession();
  try{
   if(!savedStepUploads(sessionStorage,owner,shipmentId).some(s=>sameStepUpload(s,intent)))throw Error('Saved request changed');
   const result=await lookupStepReceipt(intent);ensure();
   if(active.current&&isDraftOwner(sessionStorage,owner))setReceipt(result);
  }catch(e){if(active.current)setError(e)}finally{lock.current=false;if(active.current)setBusy(false)}
 }
 return <fieldset disabled={disabled||busy}><legend>Own historical Step evidence and receipt discovery</legend>
 <p>Read only. Historical receipts record an earlier upload; they do not authorize a new upload, Step completion or evidence reuse.</p>
 <button type="button" className="btn btn-secondary" onClick={()=>setOpen(!open)}>{open?'Hide historical evidence':'Load own historical evidence'}</button>
 {open&&<>{q.isPending?<Loading/>:q.error?<ErrorNote error={q.error}/>:current&&<>
 {current.items.length?<ul className="list">{current.items.map(x=><li key={x.documentVersionId}>{x.filename} · {x.documentType} · Step {x.stepId} · Plan {x.planRevision} / execution {x.executionVersion} · {dateTime(x.recordedAt)} · {x.linked?'Linked':'Not linked'} · {x.currentlyClean?'Recorded clean':'Not currently clean'} · Receipt {x.documentVersionId}</li>)}</ul>:<p>No own historical uploads on this page.</p>}
 <button type="button" className="btn btn-secondary" disabled={!after} onClick={()=>setAfter(undefined)}>First history page</button>{' '}<button type="button" className="btn btn-secondary" disabled={!current.hasMore} onClick={()=>setAfter(current.items.at(-1)?.documentVersionId)}>Next history page</button>{' '}<button type="button" className="btn btn-secondary" onClick={()=>void q.refetch()}>Refresh history</button>
 </>}</>}
 <button type="button" className="btn btn-secondary" onClick={reloadSaved}>Find saved upload requests</button>
 {saved&&<>{saved.length?<ul className="list">{saved.map(x=><li key={x.requestKey}>{x.filename} · Step {x.stepId} · Plan {x.planRevision} / execution {x.executionVersion} <button type="button" className="btn btn-secondary" onClick={()=>void recover(x)}>Look up receipt</button></li>)}</ul>:<p>No saved upload requests for this shipment.</p>}</>}
 {receipt&&<p role="status">Recorded receipt {receipt.documentVersionId} · Plan {receipt.planRevision} / execution {receipt.executionVersion} · {receipt.linked?'Linked':'Not linked'} · {receipt.currentlyClean?'Recorded clean':'Not currently clean'}. No new upload or transition performed; saved request retained for review.</p>}
 {error!==null&&<ErrorNote error={error}/>}
 </fieldset>;
}
