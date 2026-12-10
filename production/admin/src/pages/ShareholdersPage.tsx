import {useState} from 'react';
import {useMutation,useQuery,useQueryClient} from '@tanstack/react-query';
import {api,type ShareholderCandidate} from '../api/endpoints';
import {useMe} from '../auth/auth';
import {Card,Empty,ErrorNote,Loading,Page,Status} from '../components/ui';
export function ShareholdersPage(){
 const me=useMe(),owner=me.canReopenRegistrations===true,qc=useQueryClient();
 const [offset,setOffset]=useState(0),[selected,setSelected]=useState<ShareholderCandidate|null>(null),[reason,setReason]=useState('');
 const q=useQuery({queryKey:['shareholders',offset],queryFn:()=>api.shareholders(offset),enabled:owner,retry:false});
 const current=q.data?.items.find(x=>x.id===selected?.id);
 const stale=!!selected&&(!current||current.version!==selected.version);
 const valid=!!selected&&!stale&&(selected.shareholder_status==='active'||selected.eligible)&&reason.trim().length>0&&reason.trim().length<=1000;
 const mutation=useMutation({mutationFn:()=>{if(!valid||!selected)throw new Error('Select a current eligible record and provide a reason.');return api.setShareholder(selected.id,selected.version,selected.shareholder_status!=='active',reason.trim());},onSuccess:()=>{setSelected(null);setReason('');},onSettled:async()=>{await qc.invalidateQueries({queryKey:['shareholders']});await qc.invalidateQueries({queryKey:['shareholder-review']});}});
 if(!owner)return <Page title="Shareholders"><Empty>Owner access required.</Empty></Page>;
 const busy=q.isFetching||mutation.isPending;
 return <Page title="Shareholders"><p className="muted">Manage designation only. No funding or profit rights are activated by this action.</p>
 {q.isPending?<Loading/>:q.error?<ErrorNote error={q.error}/>:<Card title="Eligible accounts and existing designations">
 <div className="table-wrap"><table className="table"><thead><tr><th>Name</th><th>Designation</th><th>Eligible</th><th>Version</th><th>Action</th></tr></thead><tbody>{q.data.items.map(x=><tr key={x.id}><td>{x.display_name??x.id}</td><td><Status value={x.shareholder_status}/></td><td>{x.eligible?'Yes':'No'}</td><td>{x.version}</td><td><button className="btn btn-secondary btn-sm" disabled={busy||(!x.eligible&&x.shareholder_status!=='active')} onClick={()=>{setSelected(x);setReason('');}}>{x.shareholder_status==='active'?'Revoke':'Designate'}</button></td></tr>)}</tbody></table></div>
 <button className="btn btn-secondary" disabled={busy||offset===0} onClick={()=>{setSelected(null);setOffset(Math.max(0,offset-100));}}>Previous</button>{' '}<button className="btn btn-secondary" disabled={busy||!q.data.hasMore} onClick={()=>{setSelected(null);setOffset(offset+100);}}>Next</button>
 </Card>}
 {selected&&<Card title={selected.shareholder_status==='active'?'Confirm revocation':'Confirm designation'}><p>{selected.display_name??selected.id}</p>{stale&&<p role="alert">Record changed. Select its latest version.</p>}<label className="field"><span className="label">Audit reason (required)</span><textarea value={reason} maxLength={1000} disabled={busy} onChange={e=>setReason(e.target.value)}/></label><button className="btn btn-primary" disabled={!valid||busy} onClick={()=>mutation.mutate()}>Confirm</button>{' '}<button className="btn btn-secondary" disabled={mutation.isPending} onClick={()=>setSelected(null)}>Cancel</button></Card>}
 {mutation.error&&<ErrorNote error={mutation.error}/>}</Page>;
}
