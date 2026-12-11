import { useState } from 'react';
import { useQuery } from '@tanstack/react-query';
import { request } from '../api/client';
import type { paths } from '../api/schema';
import { dateTime, humanize } from '../lib/format';
import { Card, Empty, ErrorNote, Loading, Status } from './ui';

type History = paths['/api/v1/staff/approvals/{id}/history']['get']['responses'][200]['content']['application/json'];
export function ApprovalHistory({requestId,version}:{requestId:string;version:number}) {
  const [visible,setVisible]=useState(false);
  const q=useQuery({
    queryKey:['approval-history',requestId,version],
    queryFn:()=>request<History>('GET',`/api/v1/staff/approvals/${encodeURIComponent(requestId)}/history`),
    enabled:visible, retry:false, gcTime:0, staleTime:0,
  });
  return <Card title="Review history">
    <button type="button" className="btn btn-secondary btn-sm" aria-expanded={visible} onClick={()=>setVisible(v=>!v)}>{visible?'Hide history':'Show history'}</button>
    {visible&&(q.isFetching?<Loading label="Loading review history"/>:q.error?<ErrorNote error={q.error}/>:q.data?
      <>
        <p className="muted">Request status: <Status value={q.data.status}/> · Version {q.data.version}</p>
        {q.data.items.length===0?<Empty>No recorded actions.</Empty>:<div className="table-wrap"><table className="table">
          <thead><tr><th scope="col">Action</th><th scope="col">Recorded (UTC)</th><th scope="col">Actor</th><th scope="col">Assignee</th><th scope="col">Reason</th></tr></thead>
          <tbody>{q.data.items.map(item=><tr key={item.id}><td>{humanize(item.action)}</td><td>{dateTime(item.created_at)}</td><td className="mono" style={{overflowWrap:'anywhere'}}>{item.actor_id}</td><td className="mono" style={{overflowWrap:'anywhere'}}>{item.assignee_id??'—'}</td><td>{item.reason??'—'}</td></tr>)}</tbody>
        </table></div>}
        {q.data.hasMore&&<p className="muted">Showing the latest 100 recorded actions; older actions are not included.</p>}
        <button type="button" className="btn btn-secondary btn-sm" onClick={()=>void q.refetch()}>Refresh history</button>
      </>:null)}
  </Card>;
}
