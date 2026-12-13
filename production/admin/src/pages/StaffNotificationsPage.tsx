import {useRef,useState} from 'react';
import {useMutation,useQuery,useQueryClient} from '@tanstack/react-query';
import {notificationPage,markNotificationRead} from '../api/auditInbox';
import {useMe} from '../auth/auth';
import {Link} from 'react-router';
import {Page,Card,Loading,Empty,ErrorNote,Status} from '../components/ui';
import {dateTime} from '../lib/format';
import '../styles/admin-audit-inbox.css';
export function StaffNotificationsPage(){
 const me=useMe(),qc=useQueryClient();
 const [unread,setUnread]=useState(false),[cursors,setCursors]=useState<(string|null)[]>([null]);
 const before=cursors.at(-1)??null;
 const q=useQuery({queryKey:['staff-notifications',me.id,unread,before],queryFn:()=>notificationPage(unread,before),retry:false});
 const readFeedback=useRef<HTMLParagraphElement>(null);
 const [marked,setMarked]=useState(false);
 const mark=useMutation({mutationFn:markNotificationRead,onSuccess:()=>{setCursors([null]);setMarked(true);readFeedback.current?.focus();},onSettled:()=>qc.invalidateQueries({queryKey:['staff-notifications',me.id]})});
 const busy=q.isFetching||mark.isPending;
 return <Page title="Notifications">
 <Card title="Inbox"><p ref={readFeedback} tabIndex={-1} role="status" className="audit-feedback">{marked?'Notification marked as read.':''}</p><div className="audit-actions"><div className="field"><label className="label" htmlFor="staff-notification-filter">Show</label><select id="staff-notification-filter" value={unread?'unread':'all'} disabled={busy} onChange={e=>{setUnread(e.target.value==='unread');setCursors([null]);setMarked(false);}}><option value="all">All notifications</option><option value="unread">Unread only</option></select></div><button type="button" className="btn btn-secondary" disabled={busy} onClick={()=>{setMarked(false);void q.refetch();}}>Refresh</button></div>
 {mark.error&&<ErrorNote error={mark.error}/>}
 {q.isPending?<Loading/>:q.error?<ErrorNote error={q.error}/>:<>
 <p role="status">{q.data.unreadCount} unread notifications</p>
 <p className="muted">Only delivered in-app notification metadata is shown. No raw payload or external delivery controls.</p>
 {q.data.items.length===0?<Empty>No notifications on this page.</Empty>:<ul className="list">{q.data.items.map(n=><li key={n.id} className="list-row audit-notice"><div id={'notice-'+n.id}><strong>{n.kind==='approval_assigned'?'Review assigned to you':'In-app notification'}</strong><p className="muted">{dateTime(n.delivered_at)}</p>{n.kind==='approval_assigned'&&me.permissions.includes('application.review')&&<Link to="/approvals" className="btn btn-secondary btn-sm">Open review queue</Link>}<Status value={n.read_at?'Read':'Unread'}/></div>{!n.read_at&&<button type="button" className="btn btn-secondary" disabled={busy} aria-describedby={'notice-'+n.id} onClick={()=>{setMarked(false);mark.mutate(n.id);}}>Mark as read</button>}</li>)}</ul>}
 <div className="audit-actions"><button type="button" className="btn btn-secondary" disabled={busy||cursors.length===1} onClick={()=>setCursors(c=>c.slice(0,-1))}>Previous page</button><button type="button" className="btn btn-secondary" disabled={busy||!q.data.nextCursor} onClick={()=>{const next=q.data.nextCursor;if(next)setCursors(c=>[...c,next]);}}>Next page</button></div>
 <p className="muted" role="status">Page {cursors.length} · {q.data.items.length} notifications</p>
 </>}</Card>
 </Page>;
}
