import {useState} from 'react';
import {useMutation,useQuery,useQueryClient} from '@tanstack/react-query';
import {Link} from 'react-router';
import {staffDirectory,staffIdentity,manageStaff,resetStaffPassword,staffRoleList,type StaffRow,type StaffAction} from '../api/staffIdentity';
import {useMe} from '../auth/auth';
import {validNewPassword} from '../auth/passwords';
import {NewPasswordField} from '../components/NewPasswordField';
import {Page,Card,Loading,ErrorNote,Empty,Status} from '../components/ui';
import {humanize} from '../lib/format';
import {roleLabel} from '../lib/roles';
import '../styles/staff-identity.css';
import { ExportButtons } from '../components/ExportButtons';
import { staffReport } from '../lib/reports';
export function StaffDirectoryPage(){
 const me=useMe();const qc=useQueryClient();
 const identity=useQuery({queryKey:['staff-identity',me.id],queryFn:()=>staffIdentity(me.id),retry:false,staleTime:0});
 const owner=identity.isSuccess&&identity.data.roles.includes('owner');
 const allowed=owner||me.permissions.includes('staff.manage');
 const [cursors,setCursors]=useState<(string|null)[]>([null]);
 const after=cursors.at(-1)??null;
 const q=useQuery({queryKey:['staff-directory',me.id,after],queryFn:()=>staffDirectory(after),enabled:allowed,retry:false});
 const roles=useQuery({queryKey:['staff-roles',me.id],queryFn:staffRoleList,enabled:allowed,retry:false});
 const label=(code:string)=>{const role=roles.data?.find(r=>r.code===code);return role?roleLabel(role):humanize(code);};
 const [selected,setSelected]=useState<StaffRow|null>(null),[action,setAction]=useState<StaffAction|'reset_password'>('display_name'),[value,setValue]=useState(''),[reason,setReason]=useState(''),[done,setDone]=useState('');
 const current=q.data?.items.find(r=>r.id===selected?.id);
 const stale=!!selected&&(!current||current.version!==selected.version);
 const reset=()=>{setSelected(null);setValue('');setReason('');};
 const valid=!!selected&&!stale&&allowed&&!q.error&&(action==='reset_password'?validNewPassword(value):value.trim().length>0)&&reason.trim().length>0&&reason.trim().length<=1000;
 const save=useMutation({mutationFn:async()=>{if(!selected||!valid)throw new Error('Select a current staff record and reason.');if(action!=='reset_password'){await manageStaff(selected,action,value.trim(),reason.trim());return '';}await resetStaffPassword(selected,value,reason.trim());return `New password set for ${selected.username}. Give it to them yourself; it is not shown again.`;},onMutate:()=>setDone(''),onSuccess:message=>{setDone(message);reset();},onSettled:()=>qc.invalidateQueries({queryKey:['staff-directory',me.id]})});
 const busy=q.isFetching||save.isPending;
 return <Page title="Staff directory">
 {identity.isPending?<Loading/>:identity.error?<ErrorNote error={identity.error}/>:!allowed?<Empty>You need Manage staff access.</Empty>:<>
 <p className="muted"><Link to="/create-staff">Create staff</Link> or manage existing accounts. {owner?'Owner accounts cannot be changed here.':'You can change only people whose access is within your own.'} Reassign pending reviews before suspending staff or revoking roles.</p>
 {roles.error&&<ErrorNote error={roles.error}/>}
 {q.isPending?<Loading/>:q.error?<ErrorNote error={q.error}/>:<Card title="Staff accounts">
 <ExportButtons report="staff-directory" name="Staff directory" build={() => staffReport()} />
 {q.data.items.length===0?<Empty>No staff accounts on this page.</Empty>:<div className="table-wrap"><table className="table"><thead><tr><th scope="col">Name</th><th scope="col">Signs in with</th><th scope="col">Status</th><th scope="col">Roles</th><th scope="col">Version</th><th scope="col">Actions</th></tr></thead><tbody>
 {q.data.items.map(row=><tr key={row.id}><td className="staff-wrap">{row.displayName??'Not configured'}</td><td className="staff-wrap">{row.username?<bdi>{row.username}</bdi>:<>Google · <bdi>{row.email}</bdi></>}</td><td><Status value={row.status}/></td><td>{row.roles.length?row.roles.map(label).join(', '):'None'}</td><td>{row.version}</td><td><button type="button" className="btn btn-secondary btn-sm" disabled={busy||!row.canManage} onClick={()=>{setSelected(row);setAction('display_name');setValue(row.displayName??'');setReason('');setDone('');}}>Manage</button></td></tr>)}
 </tbody></table></div>}
 <div className="staff-actions"><button type="button" className="btn btn-secondary" disabled={busy||cursors.length===1} onClick={()=>{reset();setCursors(c=>c.slice(0,-1));}}>Previous page</button><button type="button" className="btn btn-secondary" disabled={busy||!q.data.nextCursor} onClick={()=>{const next=q.data.nextCursor;if(next){reset();setCursors(c=>[...c,next]);}}}>Next page</button><button type="button" className="btn btn-secondary" disabled={busy} onClick={()=>void q.refetch()}>Refresh</button></div>
 <p role="status" className="muted">Page {cursors.length} · {q.data.items.length} staff accounts</p></Card>}
 {selected&&<Card title="Confirm staff management action">
 <p className="staff-wrap">{selected.displayName??selected.username??selected.email}</p>{stale&&<p role="alert">Record changed. Select its latest version.</p>}
 <label className="field"><span className="label">Action</span><select value={action} disabled={busy} onChange={e=>{const next=e.target.value;if(next==='display_name'||next==='status'||next==='grant_role'||next==='revoke_role'||next==='reset_password'){setAction(next);setValue('');}}}><option value="display_name">Change display name</option><option value="status">Change account status</option><option value="grant_role">Grant role</option><option value="revoke_role">Revoke role</option>{selected.username&&<option value="reset_password">Reset password</option>}</select></label>
 {action==='reset_password'?<NewPasswordField label="New password" value={value} disabled={busy} onChange={setValue}/>:action==='display_name'?<label className="field"><span className="label">Name</span><input maxLength={200} value={value} disabled={busy} onChange={e=>setValue(e.target.value)}/></label>:<label className="field"><span className="label">{action==='status'?'Status':'Role'}</span><select value={value} disabled={busy} onChange={e=>setValue(e.target.value)}><option value="">Select</option>{(action==='status'?['active','suspended']:(roles.data??[]).filter(r=>r.canAssign).map(r=>r.code)).map(v=><option key={v} value={v} disabled={action==='status'?v===selected.status:action==='grant_role'?selected.roles.includes(v):!selected.roles.includes(v)}>{label(v)}</option>)}</select></label>}
 <label className="field"><span className="label">Audit reason (required)</span><textarea maxLength={1000} value={reason} disabled={busy} onChange={e=>setReason(e.target.value)}/></label>
 <div className="staff-actions"><button type="button" className="btn btn-primary" disabled={!valid||busy} onClick={()=>save.mutate()}>Confirm change</button><button type="button" className="btn btn-secondary" disabled={save.isPending} onClick={reset}>Cancel</button></div></Card>}
 {done&&<div className="status status-success" role="status">{done}</div>}
 {save.error&&<ErrorNote error={save.error}/>}
 </>}
 </Page>;
}
