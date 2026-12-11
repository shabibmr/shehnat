import {useState} from 'react';
import {useQuery} from '@tanstack/react-query';
import {staffDirectory,staffIdentity} from '../api/staffIdentity';
import {useMe} from '../auth/auth';
import {Page,Card,Loading,ErrorNote,Empty,Status} from '../components/ui';
import {humanize} from '../lib/format';
import '../styles/staff-identity.css';
export function StaffDirectoryPage(){
 const me=useMe();
 const identity=useQuery({queryKey:['staff-identity',me.id],queryFn:()=>staffIdentity(me.id),retry:false,staleTime:0});
 const owner=identity.isSuccess&&identity.data.roles.includes('owner');
 const [cursors,setCursors]=useState<(string|null)[]>([null]);
 const after=cursors.at(-1)??null;
 const q=useQuery({queryKey:['staff-directory',me.id,after],queryFn:()=>staffDirectory(after),enabled:owner,retry:false});
 return <Page title="Staff directory">
 {identity.isPending?<Loading/>:identity.error?<ErrorNote error={identity.error}/>:!owner?<Empty>Owner access required.</Empty>:<>
 <p className="muted">Review staff accounts and active roles. Provisioning, status and role changes currently require the approved operator procedure.</p>
 {q.isPending?<Loading/>:q.error?<ErrorNote error={q.error}/>:<Card title="Staff accounts">
 {q.data.items.length===0?<Empty>No staff accounts on this page.</Empty>:<div className="table-wrap"><table className="table"><thead><tr><th scope="col">Name</th><th scope="col">Email</th><th scope="col">Status</th><th scope="col">Roles</th><th scope="col">Version</th></tr></thead><tbody>
 {q.data.items.map(row=><tr key={row.id}><td className="staff-wrap">{row.displayName??'Not configured'}</td><td className="staff-wrap"><bdi>{row.email}</bdi></td><td><Status value={row.status}/></td><td>{row.roles.length?row.roles.map(humanize).join(', '):'None'}</td><td>{row.version}</td></tr>)}
 </tbody></table></div>}
 <div className="staff-actions"><button type="button" className="btn btn-secondary" disabled={q.isFetching||cursors.length===1} onClick={()=>setCursors(c=>c.slice(0,-1))}>Previous page</button><button type="button" className="btn btn-secondary" disabled={q.isFetching||!q.data.nextCursor} onClick={()=>{const next=q.data.nextCursor;if(next)setCursors(c=>[...c,next]);}}>Next page</button><button type="button" className="btn btn-secondary" disabled={q.isFetching} onClick={()=>void q.refetch()}>Refresh</button></div>
 <p role="status" className="muted">Page {cursors.length} · {q.data.items.length} staff accounts</p></Card>}
 </>}
 </Page>;
}
