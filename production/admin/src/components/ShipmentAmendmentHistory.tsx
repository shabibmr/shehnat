import {useState} from 'react';
import {useQuery} from '@tanstack/react-query';
import {readShipmentAmendments} from '../api/amendmentRead';
import {dateTime,humanize,usd} from '../lib/format';
import {Empty,ErrorNote,Loading,Status} from './ui';
import {ShipmentAmendmentCommands} from './ShipmentAmendmentCommands';

export function ShipmentAmendmentHistory({shipmentId}:{shipmentId:string}){
 const [offset,setOffset]=useState(0);
 const q=useQuery({queryKey:['shipment-amendments',shipmentId,offset],queryFn:()=>readShipmentAmendments(shipmentId,offset),retry:false});
 return <section aria-label="Effective plan and incidents">
  <h3>Effective plan and schedule</h3>
  {q.isPending?<Loading/>:q.error?<ErrorNote error={q.error}/>:<>
   <p>Plan revision {q.data.planRevision} · Effective cycle {q.data.effectiveCycleDays} days · Amendment execution gate {q.data.executionEnabled?'Enabled':'Closed'}</p>
   <p>Operations takeover: {q.data.operationsTakeover?'Recorded by server':'Not recorded'}.</p>
   {q.data.schedule?<p>Funded: {dateTime(q.data.schedule.fundedAt)} · Revised expected completion: {dateTime(q.data.schedule.expectedAt)} · {q.data.schedule.late?'Late (server reported)':q.data.schedule.expectedAt?'Not flagged late':'Schedule unavailable'}</p>:<p>Schedule unavailable.</p>}
   {q.data.plan.length?<div className="table-wrap"><table className="table"><thead><tr><th scope="col">Step</th><th scope="col">Owner</th><th scope="col">Duration / cost</th><th scope="col">Expected completion</th><th scope="col">Schedule status</th></tr></thead><tbody>{q.data.plan.map(s=>{
    const d=q.data.deadlines.find(x=>x.stepId===s.id);
    return <tr key={s.id}><td>{s.sequence}. {s.name}<div className="muted">Required: {s.requiredDocuments.join(', ')||'None specified'}</div></td><td>{humanize(s.owner)} · {s.assignee?'Assigned':'Unassigned'}</td><td>{s.duration} days · {usd(s.costCents)}</td><td>{dateTime(d?.expectedEndAt)}<div className="muted">Started: {dateTime(d?.startedAt)}</div></td><td>{d?.late?'Late (server reported)':d?.expectedEndAt?'Not flagged late':'Unavailable'}</td></tr>;
   })}</tbody></table></div>:<Empty>No effective Steps.</Empty>}
   <h3>Amendment history</h3>
   {q.data.items.length?<ul className="list">{q.data.items.map(a=><li key={a.id}>{humanize(a.kind)} · <Status value={a.status}/> · {dateTime(a.createdAt)} · Request version {a.version} · Plan revision {a.baseRevision} to {a.appliedRevision??'not applied'} · {a.changesCost?'Cost change':'No cost change'}<p>{a.reason}</p>{a.decisionReason&&<p>Decision: {a.decisionReason}</p>}</li>)}</ul>:<Empty>No amendments on this page.</Empty>}
   <h3>Incident history</h3>
   {q.data.incidents.length?<ul className="list">{q.data.incidents.map(a=><li key={a.id}>{humanize(a.kind)} · <Status value={a.status}/> · {dateTime(a.createdAt)} · Version {a.version} · Proposed outcome: {humanize(a.outcome)}<p>{a.reason}</p>{a.decisionReason&&<p>Decision: {a.decisionReason}</p>}</li>)}</ul>:<Empty>No incidents on this page.</Empty>}
   <button type="button" className="btn btn-secondary" disabled={offset===0||q.isFetching} onClick={()=>setOffset(Math.max(0,offset-100))}>Previous</button>{' '}<button type="button" className="btn btn-secondary" disabled={(!q.data.hasMore&&!q.data.incidentsHasMore)||offset>=100000||q.isFetching} onClick={()=>setOffset(offset+100)}>Next</button>
   <p className="muted">Server projection. Amendment decisions use existing independent review commands. Financial incident resolution and settlement execution are not available here.</p>
   <ShipmentAmendmentCommands shipmentId={shipmentId} projection={q.data} refreshing={q.isFetching}/>
  </>}
 </section>;
}
