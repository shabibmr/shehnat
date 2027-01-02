import {useState,type ReactNode} from 'react';
import {useQuery} from '@tanstack/react-query';
import {useMe} from '../auth/auth';
import {Empty,ErrorNote,Loading} from './ui';

interface Loaded<T>{items:T[];nextCursor:string|null}
/** A table that pages with the server's cursor. Any filter change starts again from the first page. */
export function PagedList<T extends {id:string}>({name,filters={},load,empty,head,row}:{name:string;filters?:object;load:(cursor:string|null)=>Promise<Loaded<T>>;
 empty:string;head:string[];row:(item:T)=>ReactNode}){
 const me=useMe(),filterKey=JSON.stringify(filters);
 const [paging,setPaging]=useState<{key:string;cursors:(string|null)[]}>({key:filterKey,cursors:[null]});
 const cursors=paging.key===filterKey?paging.cursors:[null],cursor=cursors.at(-1)??null;
 const q=useQuery({queryKey:[name,me.id,filterKey,cursor],queryFn:()=>load(cursor),retry:false,gcTime:0});
 if(q.isPending)return <Loading/>;
 if(q.error)return <><ErrorNote error={q.error}/><button type="button" className="btn btn-secondary" onClick={()=>void q.refetch()}>Try again</button></>;
 const next=q.data.nextCursor;
 return <>
  {!q.data.items.length?<Empty>{empty}</Empty>:
  <div className="table-wrap"><table className="table deal-list"><thead><tr>{head.map(h=><th scope="col" key={h}>{h}</th>)}</tr></thead>
  <tbody>{q.data.items.map(item=><tr key={item.id}>{row(item)}</tr>)}</tbody></table></div>}
  {(cursors.length>1||next)&&<div className="deal-actions">
   <button type="button" className="btn btn-secondary" disabled={q.isFetching||cursors.length===1} onClick={()=>setPaging({key:filterKey,cursors:cursors.slice(0,-1)})}>Previous page</button>
   <button type="button" className="btn btn-secondary" disabled={q.isFetching||!next} onClick={()=>setPaging({key:filterKey,cursors:[...cursors,next]})}>Next page</button>
  </div>}
 </>;
}
