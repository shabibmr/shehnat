import {useState,useRef,useEffect} from 'react';
import {useQuery} from '@tanstack/react-query';
import {useSearchParams} from 'react-router';
import {auditPage,auditExport,type AuditCursor,type AuditFilters} from '../api/auditInbox';
import {useMe} from '../auth/auth';
import {captureApiSession} from '../api/client';
import {normalizeAuditFilters,canExportAuditInterval} from '../lib/auditSearch';
import {Page,Card,Loading,Empty,ErrorNote} from '../components/ui';
import {dateTime,humanize} from '../lib/format';
import {ExportButtons} from '../components/ExportButtons';
import type {ExportStamp} from '../lib/exportReport';
import {auditReport} from '../lib/reports';
import '../styles/admin-audit-inbox.css';
const initial:AuditFilters={action:'',entityType:'',entityId:'',from:'',to:''};
export function AuditLogPage(){
 const me=useMe(),owner=me.canReopenRegistrations===true;
 // ?entityId= lets a record's page open its own audit trail.
 const linked=normalizeAuditFilters({...initial,entityId:useSearchParams()[0].get('entityId')??''})??initial;
 const [draft,setDraft]=useState(linked),[filters,setFilters]=useState(linked),[cursors,setCursors]=useState<(AuditCursor|null)[]>([null]);
 const cursor=cursors.at(-1)??null;
 const q=useQuery({queryKey:['audit-log',me.id,filters,cursor],queryFn:()=>auditPage(filters,cursor),enabled:owner,retry:false});
 const [exportReason,setExportReason]=useState('');
 const [exporting,setExporting]=useState(false),[exportError,setExportError]=useState<unknown>(null),[exported,setExported]=useState(false);
 const stamp=useRef<ExportStamp|null>(null);
 const generation=useRef(0);const urlRef=useRef<string|null>(null);
 useEffect(()=>()=>{generation.current++;if(urlRef.current)URL.revokeObjectURL(urlRef.current);},[]);
 const set=(key:keyof AuditFilters,value:string)=>setDraft(d=>({...d,[key]:value}));
 const normalized=normalizeAuditFilters(draft);
 const valid=normalized!==null;
 const dirty=normalized===null||Object.keys(filters).some(k=>filters[k as keyof AuditFilters]!==normalized[k as keyof AuditFilters]);
 const busy=q.isFetching||exporting;
 const bounded=canExportAuditInterval(filters);
 const exportAllowed=owner&&!busy&&!dirty&&bounded&&!!exportReason.trim()&&exportReason.trim().length<=1000;
 async function exportPage(){
  if(!exportAllowed)return;
  const sameSession=captureApiSession();
  const attempt=++generation.current;setExporting(true);setExportError(null);setExported(false);
  try{
   // Reauthorize a complete bounded interval on the server; never export cached data.
   const data=await auditExport(filters,exportReason.trim());
   if(generation.current!==attempt)return;
   sameSession();
   if(urlRef.current)URL.revokeObjectURL(urlRef.current);
   const url=URL.createObjectURL(new Blob([JSON.stringify({scope:'complete authorized interval',filters,...data},null,2)],{type:'application/json'}));
   urlRef.current=url;
   const link=document.createElement('a');link.href=url;link.download='shehnat-audit-'+data.exportId+'.json';document.body.append(link);link.click();link.remove();
   setExportReason('');setExported(true);
   setTimeout(()=>{URL.revokeObjectURL(url);if(urlRef.current===url)urlRef.current=null;},1000);
  }catch(e){if(generation.current===attempt)setExportError(e);}
  finally{if(generation.current===attempt)setExporting(false);}
 }
 if(!owner)return <Page title="Audit log"><Empty>Owner access required.</Empty></Page>;
 return <Page title="Audit log">
 <Card title="Search audit metadata"><form className="audit-filter-grid" onSubmit={e=>{e.preventDefault();if(normalized){setFilters(normalized);setCursors([null]);setExportError(null);setExported(false);setExportReason('');if(!dirty&&cursors.length===1)void q.refetch();}}}>
 <label className="field"><span className="label">Exact action</span><input maxLength={200} value={draft.action} onChange={e=>set('action',e.target.value)} disabled={busy}/></label>
 <label className="field"><span className="label">Entity type</span><input maxLength={100} value={draft.entityType} onChange={e=>set('entityType',e.target.value)} disabled={busy}/></label>
 <label className="field"><span className="label">Entity ID</span><input value={draft.entityId} onChange={e=>set('entityId',e.target.value.trim())} disabled={busy}/></label>
 <label className="field"><span className="label">From date (UTC)</span><input type="date" value={draft.from} onChange={e=>set('from',e.target.value)} disabled={busy}/></label>
 <label className="field"><span className="label">Before date (UTC, exclusive)</span><input type="date" value={draft.to} onChange={e=>set('to',e.target.value)} disabled={busy}/></label>
 <button className="btn btn-primary" type="submit" disabled={!valid||busy}>Search</button>
 {!valid&&<p role="alert">Enter a valid entity UUID and UTC dates, with an end date later than the start date.</p>}
 {dirty&&valid&&<p className="muted" role="status">Search to apply the edited filters before exporting.</p>}
 </form></Card>
 {q.isPending?<Loading/>:q.error?<Card title="Audit search unavailable"><ErrorNote error={q.error}/><button type="button" className="btn btn-secondary" disabled={busy} onClick={()=>void q.refetch()}>Retry search</button></Card>:<Card title="Recorded audit events">
 <p className="muted">Metadata only. Sensitive details and raw request content are excluded. Export includes all matching metadata in a selected interval of up to 31 days and 1,000 events. Larger requests are rejected; narrow the filters or dates.</p>
 {q.data.items.length===0?<Empty>No matching events.</Empty>:<div className="table-wrap audit-table-region" role="region" aria-label="Recorded audit events" tabIndex={0}><table className="table"><thead><tr><th scope="col">Recorded</th><th scope="col">Action</th><th scope="col">Entity</th><th scope="col">Actor</th></tr></thead><tbody>{q.data.items.map(r=><tr key={r.id}><td>{dateTime(r.created_at)}</td><td className="audit-wrap">{r.action}</td><td className="audit-wrap">{humanize(r.entity_type)}<br/><bdi>{r.entity_id??'—'}</bdi></td><td className="audit-wrap">{r.actor_kind==='system'?'System':<bdi>{r.actor_id??'—'}</bdi>}</td></tr>)}</tbody></table></div>}
 <div className="audit-actions"><button type="button" className="btn btn-secondary" disabled={busy||cursors.length===1} onClick={()=>setCursors(c=>c.slice(0,-1))}>Previous page</button><button type="button" className="btn btn-secondary" disabled={busy||!q.data.nextCursor} onClick={()=>{const next=q.data.nextCursor;if(next)setCursors(c=>[...c,next]);}}>Next page</button></div>
 <p className="muted" role="status">Page {cursors.length} · {q.data.items.length} events</p>
 <label className="field"><span className="label">Export audit reason (required)</span><textarea value={exportReason} maxLength={1000} disabled={busy} onChange={e=>setExportReason(e.target.value)}/></label>
 {!bounded&&<p className="muted">Search with both UTC date bounds, up to 31 days, before exporting.</p>}
 <button type="button" className="btn btn-secondary" disabled={!exportAllowed} onClick={()=>void exportPage()}>{exporting?'Preparing export…':'Export matching interval (JSON)'}</button>
 <ExportButtons report="audit-log" name="Audit log" disabled={!exportAllowed} build={async()=>{const data=await auditExport(filters,exportReason.trim());stamp.current=data;return auditReport(filters,data);}} record={()=>{setExportReason('');return stamp.current!;}}/>
 {exported&&<p role="status">Audit export download requested.</p>}
 {exportError!==null&&<ErrorNote error={exportError}/>}</Card>}
 </Page>;
}
