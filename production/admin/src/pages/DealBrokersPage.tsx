import {useState} from 'react';
import {useMutation,useQuery,useQueryClient} from '@tanstack/react-query';
import {dealBrokers,exposureHistory,changeExposure,changeBrokerStatus,sameBrokerSnapshot,type Broker} from '../api/dealBrokers';
import {ApiError,captureApiSession} from '../api/client';
import {createReviewCommandLock} from '../lib/reviewCommandLock';
import {useMe} from '../auth/auth';
import {Page,Card,Empty,Loading,ErrorNote,Status} from '../components/ui';
import {usd,usdToCents,dateTime} from '../lib/format';
import '../styles/deal-brokers.css';
import { ExportButtons } from '../components/ExportButtons';
import { dealBrokersReport, exposureHistoryReport } from '../lib/reports';
function History({id,name}:{id:string;name:string}){
 const me=useMe();const [cursors,setCursors]=useState<(string|null)[]>([null]);const cursor=cursors.at(-1)??null;
 const q=useQuery({queryKey:['broker-exposure-history',me.id,id,cursor],queryFn:()=>exposureHistory(id,cursor),retry:false,gcTime:0});
 return <Card title="Exposure history">{q.isPending?<Loading/>:q.error?<ErrorNote error={q.error}/>:<>
 <ExportButtons report="exposure-history" name="Exposure history" entityId={id} build={() => exposureHistoryReport(id, name)} />
 <p className="muted">Recorded initial approvals and exposure amendments. Older approvals may not record a source or reason; missing information is not inferred.</p>
 {!q.data.items.length?<Empty>No recorded exposure history.</Empty>:<div className="table-wrap"><table className="table"><thead><tr><th scope="col">Recorded</th><th scope="col">Event</th><th scope="col">Previous limit</th><th scope="col">New limit</th><th scope="col">Profile version</th><th scope="col">Reason</th><th scope="col">Actor</th></tr></thead><tbody>{q.data.items.map(r=><tr key={r.id}><td>{dateTime(r.createdAt)}</td><td>{r.kind==='amendment'?'Amendment':r.source==='default'?'Initial approval · Default':r.source==='owner_override'?'Initial approval · Owner override':'Initial approval'}</td><td><bdi>{usd(r.previous)}</bdi></td><td><bdi>{usd(r.next)}</bdi></td><td>{r.profileVersion??'—'}</td><td className="broker-wrap">{r.reason??"—"}</td><td className="broker-wrap"><bdi>{r.actorId}</bdi></td></tr>)}</tbody></table></div>}
 <div className="broker-actions"><button type="button" className="btn btn-secondary" disabled={q.isFetching||cursors.length===1} onClick={()=>setCursors(c=>c.slice(0,-1))}>Previous history page</button><button type="button" className="btn btn-secondary" disabled={q.isFetching||!q.data.nextCursor} onClick={()=>{const next=q.data.nextCursor;if(next)setCursors(c=>[...c,next]);}}>Next history page</button></div>
 </>}</Card>;
}
export function DealBrokersPage(){
 const me=useMe(),owner=me.canReopenRegistrations===true,qc=useQueryClient();
 const [cursors,setCursors]=useState<(string|null)[]>([null]),[selected,setSelected]=useState<Broker|null>(null),[historyId,setHistoryId]=useState<string|null>(null);
 const [amount,setAmount]=useState(''),[reason,setReason]=useState(''),[mode,setMode]=useState<'exposure'|'status'>('exposure');
 const cursor=cursors.at(-1)??null;
 const q=useQuery({queryKey:['deal-brokers',me.id,cursor],queryFn:()=>dealBrokers(cursor),enabled:owner,retry:false});
 const current=q.data?.items.find(r=>r.id===selected?.id);
 const stale=!!selected&&!sameBrokerSnapshot(selected,current);
 const [commandPending,setCommandPending]=useState(false);
 const [commandLock]=useState(()=>createReviewCommandLock(setCommandPending));
 const cents=usdToCents(amount);
 const valid=!!selected&&!stale&&(mode==='status'?['active','suspended'].includes(selected.status):!!cents&&cents!=='0'&&cents!==selected.limit&&cents.length<=18)&&reason.trim().length>0&&reason.trim().length<=1000;
 const reset=()=>{setSelected(null);setReason('');setAmount('');};
 const change=useMutation({mutationFn:():Promise<void>=>commandLock.run(async()=>{
  if(!owner||!selected||!valid||q.isFetching||q.error)throw new ApiError(409,'stale_version');
  const reviewed=selected,assertSession=captureApiSession();
  try{
   const fresh=await dealBrokers(cursor);
   assertSession();
   if(!sameBrokerSnapshot(reviewed,fresh.items.find(r=>r.id===reviewed.id)))throw new ApiError(409,'stale_version');
   if(mode==='status')await changeBrokerStatus(reviewed,reviewed.status==='active'?'suspended':'active',reason.trim());
   else{
    if(!cents)throw new ApiError(400,'invalid_request');
    await changeExposure(reviewed,cents,reason.trim());
   }
   assertSession();
  }finally{
   let currentSession=true;
   try{assertSession();}catch{currentSession=false;}
   if(currentSession){
    await Promise.all([qc.invalidateQueries({queryKey:['deal-brokers',me.id]}),qc.invalidateQueries({queryKey:['broker-exposure-history',me.id]})]);
    assertSession();
   }
  }
 }),retry:false,onSuccess:reset});
 if(!owner)return <Page title="Deal Brokers"><Empty>Owner access required.</Empty></Page>;
 const busy=q.isFetching||commandPending||change.isPending;
 return <Page title="Deal Brokers">
 <p className="muted">Exposure amendments affect future eligibility checks; this action does not move funds or change existing listing terms. Suspension is blocked while active listings or shareholder designation exist; reactivation requires current eligibility. Existing commitments are not transferred or cancelled.</p>
 {change.error&&<ErrorNote error={change.error}/>}
 {q.isPending?<Loading/>:q.error?<ErrorNote error={q.error}/>:<Card title="Approved broker directory">
 <ExportButtons report="deal-brokers" name="Deal Brokers" build={() => dealBrokersReport()} />
 {!q.data.items.length?<Empty>No Deal Brokers on this page.</Empty>:<div className="table-wrap"><table className="table"><thead><tr><th scope="col">Deal Broker</th><th scope="col">Role status</th><th scope="col">Exposure limit</th><th scope="col">Actions</th></tr></thead><tbody>{q.data.items.map(r=><tr key={r.id}><td className="broker-wrap">{r.name??r.id}</td><td><Status value={r.status}/></td><td><bdi>{usd(r.limit)}</bdi></td><td className="row-actions"><button type="button" className="btn btn-secondary btn-sm" disabled={busy||!['active','suspended'].includes(r.status)} onClick={()=>{setMode('exposure');setSelected(r);setAmount('');setReason('');}}>Amend exposure</button><button type="button" className="btn btn-secondary btn-sm" disabled={busy||!['active','suspended'].includes(r.status)} onClick={()=>{setMode('status');setSelected(r);setAmount('');setReason('');}}>{r.status==='active'?'Suspend':'Reactivate'}</button><button type="button" className="btn btn-secondary btn-sm" disabled={busy} onClick={()=>setHistoryId(r.id)}>History</button></td></tr>)}</tbody></table></div>}
 <div className="broker-actions"><button type="button" className="btn btn-secondary" disabled={busy||cursors.length===1} onClick={()=>{reset();setHistoryId(null);setCursors(c=>c.slice(0,-1));}}>Previous page</button><button type="button" className="btn btn-secondary" disabled={busy||!q.data.nextCursor} onClick={()=>{const next=q.data.nextCursor;if(next){reset();setHistoryId(null);setCursors(c=>[...c,next]);}}}>Next page</button><button type="button" className="btn btn-secondary" disabled={busy} onClick={()=>void q.refetch()}>Refresh</button></div></Card>}
 {selected&&<Card title={mode==='exposure'?'Confirm exposure amendment':selected.status==='active'?'Confirm suspension':'Confirm reactivation'}>
 <p className="broker-wrap">{selected.name??selected.id} · Current limit <bdi>{usd(selected.limit)}</bdi></p>
 {stale&&<p role="alert">Record changed. Select its latest version.</p>}
 {mode==='exposure'?<label className="field"><span className="label">New exposure limit (USD)</span><input inputMode="decimal" value={amount} onChange={e=>setAmount(e.target.value)} disabled={busy}/></label>:<p>Proposed status: {selected.status==='active'?'Suspended':'Active'}. No financial posting is performed.</p>}
 <label className="field"><span className="label">Audit reason (required)</span><textarea maxLength={1000} value={reason} onChange={e=>setReason(e.target.value)} disabled={busy}/></label>
 {mode==='exposure'&&cents&&<p>Proposed limit: <bdi>{usd(cents)}</bdi></p>}
 <div className="broker-actions"><button type="button" className="btn btn-primary" disabled={!valid||busy||!!q.error} onClick={()=>{if(!busy)change.mutate();}}>Confirm change</button><button type="button" className="btn btn-secondary" disabled={commandPending||change.isPending} onClick={reset}>Cancel</button></div></Card>}
 {historyId&&<><button type="button" className="btn btn-secondary" onClick={()=>setHistoryId(null)}>Close history</button><History key={historyId} id={historyId} name={q.data?.items.find(r=>r.id===historyId)?.name??historyId}/></>}
 </Page>;
}
