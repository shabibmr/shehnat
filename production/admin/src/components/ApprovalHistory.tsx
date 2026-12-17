import { useId, useState } from 'react';
import { useQuery } from '@tanstack/react-query';
import { request } from '../api/client';
import type { paths } from '../api/schema';
import { dateTime, humanize } from '../lib/format';
import { Card, Empty, ErrorNote, Status } from './ui';
import { ReviewLoading } from './ReviewLoading';
import '../styles/review.css';

type History = paths['/api/v1/staff/approvals/{id}/history']['get']['responses'][200]['content']['application/json'];
// Only mount the query while the reviewer explicitly opens the panel.
function HistoryContent({requestId,version}:{requestId:string;version:number}){
  const [cursors,setCursors]=useState<string[]>([]);
  const before=cursors.at(-1);
  const q=useQuery({
    queryKey:['approval-history',requestId,version,before],
    queryFn:()=>{
      const path=`/api/v1/staff/approvals/${encodeURIComponent(requestId)}/history`;
      return request<History>('GET',before?`${path}?${new URLSearchParams({before})}`:path);
    },
    retry:false, gcTime:0, staleTime:0, refetchOnMount:'always',
  });
  if(q.isPending||q.isFetching)return <ReviewLoading label="Loading review history"/>;
  if(q.error)return <>
    <ErrorNote error={q.error}/>
    <div className="review-actions">
      <button type="button" className="btn btn-secondary btn-sm" onClick={()=>void q.refetch()}>Retry history</button>
      {before&&<button type="button" className="btn btn-secondary btn-sm" onClick={()=>setCursors([])}>Latest actions</button>}
    </div>
  </>;
  const data=q.data;
  return <>
    <p className="muted">Request status: <Status value={data.status}/> · Version {data.version}</p>
    {data.items.length===0?<Empty>No recorded actions.</Empty>:<ol className="list review-history">
      {data.items.map(item=><li className="review-history-row" key={item.id}>
        <div className="review-history-heading"><strong>{humanize(item.action)}</strong><span className="review-help muted">{dateTime(item.created_at)}</span></div>
        <dl className="review-history-fields">
          <div><dt>Actor</dt><dd><bdi className="review-identifier" dir="ltr">{item.actor_id}</bdi></dd></div>
          <div><dt>Assignee</dt><dd>{item.assignee_id?<bdi className="review-identifier" dir="ltr">{item.assignee_id}</bdi>:'—'}</dd></div>
          <div><dt>Step</dt><dd><bdi className="review-identifier" dir="ltr">{item.step_id}</bdi></dd></div>
          <div><dt>Reason</dt><dd>{item.reason??'—'}</dd></div>
        </dl>
      </li>)}
    </ol>}
    <div className="review-actions">
      {before&&<button type="button" className="btn btn-secondary btn-sm" onClick={()=>setCursors(previous=>previous.slice(0,-1))}>Newer actions</button>}
      {data.hasMore&&data.nextCursor&&<button type="button" className="btn btn-secondary btn-sm" onClick={()=>{
        const cursor=data.nextCursor;
        if(cursor)setCursors(previous=>[...previous,cursor]);
      }}>Older actions</button>}
      <button type="button" className="btn btn-secondary btn-sm" onClick={()=>before?setCursors([]):void q.refetch()}>
        {before?'Latest actions':'Refresh history'}
      </button>
    </div>
  </>;
}
export function ApprovalHistory({requestId,version}:{requestId:string;version:number}) {
  const panelId=useId();
  const [visible,setVisible]=useState(false);
  return <Card title="Review history">
    <div className="review-actions"><button type="button" className="btn btn-secondary btn-sm" aria-expanded={visible} aria-controls={panelId} onClick={()=>setVisible(v=>!v)}>{visible?'Hide history':'Show history'}</button></div>
    <div id={panelId} className="review-history-panel" hidden={!visible}>
      {visible&&<HistoryContent requestId={requestId} version={version}/>}
    </div>
  </Card>;
}
