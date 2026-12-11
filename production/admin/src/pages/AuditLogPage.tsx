import {useState,useRef,useEffect} from 'react';
import {useQuery} from '@tanstack/react-query';
import {auditPage,type AuditCursor,type AuditFilters} from '../api/auditInbox';
import {useMe} from '../auth/auth';
import {Page,Card,Loading,Empty,ErrorNote} from '../components/ui';
import {dateTime,humanize} from '../lib/format';
import '../styles/admin-audit-inbox.css';
const initial:AuditFilters={action:'',entityType:'',entityId:'',from:'',to:''};
function utcDay(day:string){return day?day+'T00:00:00Z':'';}
export function AuditLogPage(){
 const me=useMe(),owner=me.canReopenRegistrations===true;
 const [draft,setDraft]=useState(initial),[filters,setFilters]=useState(initial),[cursors,setCursors]=useState<(AuditCursor|null)[]>([null]);
 const cursor=cursors.at(-1)??null;
 const q=useQuery({queryKey:['audit-log',me.id,filters,cursor],queryFn:()=>auditPage(filters,cursor),enabled:owner,retry:false});
 const [exporting,setExporting]=useState(false),[exportError,setExportError]=useState<unknown>(null);
 const generation=useRef(0);const urlRef=useRef<string|null>(null);
 useEffect(()=>()=>{generation.current++;if(urlRef.current)URL.revokeObjectURL(urlRef.current);},[]);
 const set=(key:keyof AuditFilters,value:string)=>setDraft(d=>({...d,[key]:value}));
 const validId=!draft.entityId||/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(draft.entityId);
 const valid=validId&&(!draft.from||!draft.to||draft.from<draft.to);
 const busy=q.isFetching||exporting;
 async function exportPage(){
  const attempt=++generation.current;setExporting(true);setExportError(null);
  try{
   // Reauthorize and fetch the current bounded page, never export cached data.
   const data=await auditPage(filters,cursor);
   if(generation.current!==attempt)return;
   if(urlRef.current)URL.revokeObjectURL(urlRef.current);
   const url=URL.createObjectURL(new Blob([JSON.stringify({scope:'current authorized page',filters,cursor,items:data.items,nextCursor:data.nextCursor},null,2)],{type:'application/json'}));
   urlRef.current=url;
   const link=document.createElement('a');link.href=url;link.download='shehnat-audit-page.json';document.body.append(link);link.click();link.remove();
   setTimeout(()=>{URL.revokeObjectURL(url);if(urlRef.current===url)urlRef.current=null;},1000);
  }catch(e){if(generation.current===attempt)setExportError(e);}
  finally{if(generation.current===attempt)setExporting(false);}
 }
 if(!owner)return <Page title="Audit log"><Empty>Owner access required.</Empty></Page>;
 return <Page title="Audit log">
 <Card title="Search audit metadata"><form className="audit-filter-grid" onSubmit={e=>{e.preventDefault();if(valid){setFilters({...draft,action:draft.action.trim(),entityType:draft.entityType.trim(),from:utcDay(draft.from),to:utcDay(draft.to)});setCursors([null]);setExportError(null);}}}>
 <label className="field"><span className="label">Exact action</span><input maxLength={200} value={draft.action} onChange={e=>set('action',e.target.value)} disabled={busy}/></label>
 <label className="field"><span className="label">Entity type</span><input maxLength={100} value={draft.entityType} onChange={e=>set('entityType',e.target.value)} disabled={busy}/></label>
 <label className="field"><span className="label">Entity ID</span><input value={draft.entityId} onChange={e=>set('entityId',e.target.value.trim())} disabled={busy}/></label>
 <label className="field"><span className="label">From date (UTC)</span><input type="date" value={draft.from} onChange={e=>set('from',e.target.value)} disabled={busy}/></label>
 <label className="field"><span className="label">Before date (UTC, exclusive)</span><input type="date" value={draft.to} onChange={e=>set('to',e.target.value)} disabled={busy}/></label>
 <button className="btn btn-primary" type="submit" disabled={!valid||busy}>Search</button>
 {!valid&&<p role="alert">Enter a valid entity UUID and an end date later than the start date.</p>}
 </form></Card>
 {q.isPending?<Loading/>:q.error?<ErrorNote error={q.error}/>:<Card title="Recorded audit events">
 <p className="muted">Metadata only. Sensitive details and raw request content are excluded. Export downloads one newly authorized page, not the entire log.</p>
 {q.data.items.length===0?<Empty>No matching events.</Empty>:<div className="table-wrap"><table className="table"><thead><tr><th scope="col">Recorded</th><th scope="col">Action</th><th scope="col">Entity</th><th scope="col">Actor</th></tr></thead><tbody>{q.data.items.map(r=><tr key={r.id}><td>{dateTime(r.created_at)}</td><td className="audit-wrap">{r.action}</td><td className="audit-wrap">{humanize(r.entity_type)}<br/><bdi>{r.entity_id??'—'}</bdi></td><td className="audit-wrap">{r.actor_kind==='system'?'System':<bdi>{r.actor_id??'—'}</bdi>}</td></tr>)}</tbody></table></div>}
 <div className="audit-actions"><button type="button" className="btn btn-secondary" disabled={busy||cursors.length===1} onClick={()=>setCursors(c=>c.slice(0,-1))}>Previous page</button><button type="button" className="btn btn-secondary" disabled={busy||!q.data.nextCursor} onClick={()=>{const next=q.data.nextCursor;if(next)setCursors(c=>[...c,next]);}}>Next page</button><button type="button" className="btn btn-secondary" disabled={busy||!q.data.items.length} onClick={()=>void exportPage()}>{exporting?'Preparing export…':'Export page (JSON)'}</button></div>
 <p className="muted" role="status">Page {cursors.length} · {q.data.items.length} events</p>
 {exportError!==null&&<ErrorNote error={exportError}/>}</Card>}
 </Page>;
}
