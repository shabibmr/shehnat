import {useState} from 'react';
import {useMe} from '../auth/auth';
import {useQuery} from '@tanstack/react-query';
import {configurationCatalogue,type CatalogueKind} from '../api/configuration';
import {Card,Empty,ErrorNote,Loading,Status} from './ui';
import {dateTime} from '../lib/format';
const kinds:{kind:CatalogueKind;label:string}[]=[{kind:'financial-rules',label:'Financial rule versions'},{kind:'approval-workflows',label:'Approval workflows'},{kind:'step-templates',label:'Step plan templates'}];
function Catalogue({kind,label}:{kind:CatalogueKind;label:string}){
 const me=useMe();
 const [offset,setOffset]=useState(0);
 const q=useQuery({queryKey:['configuration-catalogue',me.id,kind,offset],queryFn:()=>configurationCatalogue(kind,offset),retry:false,gcTime:0});
 return <Card title={label}>{q.isPending?<Loading/>:q.error?<ErrorNote error={q.error}/>:<>{q.data.items.length?<div className="table-wrap"><table className="table"><thead><tr><th scope="col">Name / code</th><th scope="col">Revision</th><th scope="col">Status</th><th scope="col">Context</th>{kind==='financial-rules'&&<th scope="col">Recorded effective interval</th>}</tr></thead><tbody>{q.data.items.map(x=><tr key={x.id}><td>{x.name}<div className="muted">{x.code}</div></td><td>{x.revision}</td><td><Status value={x.status}/></td><td>{x.context??'—'}</td>{kind==='financial-rules'&&<td>{dateTime(x.effectiveFrom)} – {dateTime(x.effectiveTo)}</td>}</tr>)}</tbody></table></div>:<Empty>No versions are recorded.</Empty>}<button type="button" className="btn btn-secondary" disabled={offset===0||q.isFetching} onClick={()=>setOffset(Math.max(0,offset-100))}>Previous</button> <button type="button" className="btn btn-secondary" disabled={!q.data.hasMore||offset>=100000||q.isFetching} onClick={()=>setOffset(offset+100)}>Next</button></>}</Card>;
}
export function ConfigurationCatalogue(){const [open,setOpen]=useState(false);return <Card title="Versioned configuration"><p>Read-only catalogue. Recorded dates and statuses describe stored revisions, not current execution authority or approval to activate financial rules. No publication or activation commands are exposed here.</p><button type="button" className="btn btn-secondary" onClick={()=>setOpen(!open)}>{open?'Hide catalogue':'Load version catalogue'}</button>{open&&kinds.map(k=><Catalogue key={k.kind} {...k}/>)}</Card>;}
