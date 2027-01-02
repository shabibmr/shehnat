import {useState} from 'react';
import {useQuery} from '@tanstack/react-query';
import {operationsReporting} from '../api/operationsReporting';
import {OperationsOverdue} from './RemainingReports';
import {validRange} from '../api/financialOverview';
import {Card,Empty,ErrorNote,Loading} from './ui';
import {dateTime,humanize} from '../lib/format';
import { ExportButtons } from './ExportButtons';
import { operationsReport } from '../lib/reports';
function Counts({label,values}:{label:string;values:Record<string,string>}){
 return <section><h3>{label}</h3>{Object.keys(values).length?<dl className="details">{Object.entries(values).map(([key,count])=><div className="details-row" key={key}><dt>{humanize(key)}</dt><dd>{count}</dd></div>)}</dl>:<Empty>No counts returned.</Empty>}</section>;
}
export function OperationsOverview(){
 const q=useQuery({queryKey:['operations-overview'],queryFn:operationsReporting.overview,retry:false});
 const [from,setFrom]=useState(''),[until,setUntil]=useState(''),[range,setRange]=useState<{from:string;until:string}|null>(null);
 const a=useQuery({queryKey:['operations-activity',range],queryFn:()=>{if(!range)throw Error('Select a date range');return operationsReporting.activity(range.from,range.until);},enabled:range!==null,retry:false});
 return <><OperationsOverdue/><Card title="Operations overview"><ExportButtons report="operations-overview" name="Operations overview" build={() => operationsReport(range)} /><p>Read-only cross-listing operational reporting. Global overdue queue uses server effective schedules.</p>
 {q.isPending?<Loading/>:q.error?<ErrorNote error={q.error}/>:<><p>Live listings: {q.data.liveListings} · As of {dateTime(q.data.asOf)}</p><p>Amendment-aware: {q.data.amendmentAware?'Yes':'No — report coverage is limited'}</p><Counts label="Live shipment stages" values={q.data.shipmentStages}/><Counts label="Live listing expense statuses" values={q.data.expenseStatuses}/></>}
 <button type="button" className="btn btn-secondary" disabled={q.isFetching} onClick={()=>void q.refetch()}>Refresh overview</button>
 <h3>Operations activity</h3><p>UTC creation dates; end exclusive, maximum 366 days. Expense statuses are current, not historical. Activity includes amendment and incident actions. Effective Step statuses are current for approved shipments created in this window, not historical.</p>
 <form onSubmit={e=>{e.preventDefault();if(validRange(from,until))setRange({from,until});}}><label className="field"><span className="label">From</span><input type="date" value={from} onChange={e=>setFrom(e.target.value)}/></label><label className="field"><span className="label">Until (exclusive)</span><input type="date" value={until} onChange={e=>setUntil(e.target.value)}/></label><button type="submit" className="btn btn-secondary" disabled={!validRange(from,until)||a.isFetching}>Load activity</button></form>
 {range&&(a.isPending?<Loading/>:a.error?<ErrorNote error={a.error}/>:<><p>{range.from} to {range.until} · As of {dateTime(a.data.asOf)}</p><Counts label="Execution actions" values={a.data.executionActions}/><Counts label="Current expense statuses" values={a.data.expenseCurrentStatuses}/><Counts label="Amendment actions" values={a.data.amendmentActions}/><Counts label="Incident actions" values={a.data.incidentActions}/><Counts label="Current effective Step statuses" values={a.data.effectiveStepCurrentStatuses}/></>)}
 </Card></>;
}
