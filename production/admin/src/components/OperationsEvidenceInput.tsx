import {useRef,useState} from 'react';
import {uploadOperationsEvidence,evidenceMime,type OperationsEvidenceKind} from '../api/operationsEvidence';
import {ErrorNote} from './ui';

export function OperationsEvidenceInput({shipmentId,kind,value,disabled,onChange}:{shipmentId:string;kind:OperationsEvidenceKind;value:string;disabled:boolean;onChange:(id:string)=>void}){
 const [file,setFile]=useState<File|null>(null),[busy,setBusy]=useState(false),[error,setError]=useState<unknown>(null),[invalid,setInvalid]=useState(false);
 const lock=useRef(false),input=useRef<HTMLInputElement>(null);
 const changeFile=(next:File|null)=>{if(lock.current)return;onChange('');setError(null);setInvalid(false);setFile(next);if(next){try{evidenceMime(next);}catch{setInvalid(true);}}};
 const upload=async()=>{if(disabled||lock.current||!file||invalid)return;lock.current=true;setBusy(true);setError(null);onChange('');
  try{const id=await uploadOperationsEvidence(shipmentId,kind,file);onChange(id);setFile(null);if(input.current)input.current.value='';}
  catch(e){setError(e);}finally{lock.current=false;setBusy(false);}
 };
 return <fieldset disabled={disabled||busy}><legend>{kind==='amendment_evidence'?'Amendment evidence':'Incident evidence'}</legend>
 <p>Upload PDF, JPEG or PNG (up to 5 MiB) for this shipment, or enter an existing clean evidence version. The server verifies the shipment, purpose and scan status again when submitting.</p>
 <label className="field">Evidence file<input ref={input} type="file" accept="application/pdf,image/jpeg,image/png" onChange={e=>changeFile(e.target.files?.[0]??null)}/></label>
 {invalid&&<p role="alert">Select a nonempty PDF, JPEG or PNG up to 5 MiB with a filename of at most 200 characters.</p>}
 <button type="button" className="btn btn-secondary" disabled={!file||invalid||busy||disabled} onClick={()=>void upload()}>{busy?'Uploading and scanning…':'Upload and scan'}</button>
 <label className="field">Clean evidence document version UUID<input maxLength={36} value={value} onChange={e=>{setFile(null);setInvalid(false);setError(null);if(input.current)input.current.value='';onChange(e.target.value);}}/></label>
 {error!==null&&<ErrorNote error={error}/>}
 </fieldset>;
}
