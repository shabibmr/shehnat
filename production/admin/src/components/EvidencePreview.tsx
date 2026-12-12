import { useEffect, useId, useRef, useState, type ReactNode } from 'react';
import { ApiError } from '../api/client';
import { validatePreview } from '../lib/evidencePreview';
import { ErrorNote } from './ui';
import { ReviewLoading } from './ReviewLoading';
import '../styles/review.css';

// No query cache, storage or public evidence URL. The parent keys this by
// request/version/document and unmounts it on navigation or session loss.
export function EvidencePreview({load,mime,label,children}:{load:()=>Promise<Blob>;mime:string;label:string;children?:ReactNode}) {
  const panelId=useId();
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
  const expanded=Boolean(blob||pending||error!==null);
  return <div className="review-evidence">
    <div className="review-actions">
      <button type="button" className="btn btn-secondary btn-sm" aria-controls={panelId} aria-expanded={expanded}
        aria-label={expanded?`Close preview: ${label}`:`Preview ${label}`}
        onClick={expanded?close:()=>void open()}>{expanded?'Close preview':'Preview'}</button>
      {children}
    </div>
    <div id={panelId} className="review-preview-panel" hidden={!expanded} aria-busy={pending}>
      {(pending||(blob&&!url))&&<ReviewLoading label="Loading private evidence"/>}
      {error!==null&&(error instanceof ApiError?<ErrorNote error={error}/>:<div className="status status-danger" role="alert"><span className="status-word">Preview unavailable.</span> The evidence could not be safely displayed.</div>)}
      {blob&&url&&(mime==='application/pdf'?
        <><iframe className="review-preview-pdf" title={`PDF preview: ${label}`} src={url} sandbox="" referrerPolicy="no-referrer"/>
        <p className="review-help muted">If your browser cannot display a sandboxed PDF, use the existing Open or Download control.</p></>:
        <img className="review-preview-image" src={url} alt={`Evidence: ${label}`}/>)}
    </div>
  </div>;
}
