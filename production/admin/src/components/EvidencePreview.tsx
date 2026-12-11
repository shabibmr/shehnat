import { useEffect, useRef, useState } from 'react';
import { validatePreview } from '../lib/evidencePreview';
import { ErrorNote, Loading } from './ui';

// No query cache, storage or public evidence URL. The parent keys this by
// review/revision/document and unmounts it on navigation or session loss.
export function EvidencePreview({load,mime,label}:{load:()=>Promise<Blob>;mime:string;label:string}) {
  const [blob,setBlob] = useState<Blob|null>(null);
  const [url,setUrl] = useState<string|null>(null);
  const [pending,setPending] = useState(false);
  const [error,setError] = useState<unknown>(null);
  const epoch = useRef(0);
  useEffect(()=>()=>{epoch.current++;},[]);
  useEffect(()=>{
    if(!blob){setUrl(null);return;}
    const objectUrl = URL.createObjectURL(blob);
    setUrl(objectUrl);
    return ()=>URL.revokeObjectURL(objectUrl);
  },[blob]);
  const close = ()=>{
    epoch.current++;
    setBlob(null);setUrl(null);setError(null);setPending(false);
  };
  const open = async ()=>{
    const attempt=++epoch.current;
    setError(null);setPending(true);
    try{
      const result=await validatePreview(await load(),mime);
      if(epoch.current===attempt)setBlob(result);
    }catch(e){if(epoch.current===attempt)setError(e);}
    finally{if(epoch.current===attempt)setPending(false);}
  };
  return <div style={{minWidth:0}}>
    {blob||pending||error!==null ?
      <button type="button" className="btn btn-secondary btn-sm" onClick={close}>Close preview</button> :
      <button type="button" className="btn btn-secondary btn-sm" onClick={()=>void open()} aria-label={`Preview ${label}`}>Preview</button>}
    {pending&&<Loading label="Loading private evidence"/>}
    {error!==null&&<ErrorNote error={error}/>}
    {blob&&url&&(mime==='application/pdf'?
      <><iframe title={`PDF preview: ${label}`} src={url} sandbox="" referrerPolicy="no-referrer" style={{width:'100%',minHeight:'24rem',border:0}}/>
      <p className="muted small">If your browser cannot display a sandboxed PDF, use the existing Open or Download control.</p></>:
      <img src={url} alt={`Evidence: ${label}`} style={{display:'block',maxWidth:'100%',maxHeight:'32rem',objectFit:'contain'}}/>)}
  </div>;
}
