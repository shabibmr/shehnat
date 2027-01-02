import {useState} from 'react';
import {Link} from 'react-router';
import {useQuery} from '@tanstack/react-query';
import {readExposure,readOperationsOverdue} from '../api/adminReviewModels';
import {Card,Empty,ErrorNote,Loading} from './ui';
import {dateTime,usd} from '../lib/format';
import { ExportButtons } from './ExportButtons';
import { overdueShipmentsReport } from '../lib/reports';
export function TreasuryExposure(){
 const q=useQuery({queryKey:['treasury-exposure'],queryFn:readExposure,retry:false});
 return <Card title="Recorded Treasury principal exposure"><p>Recorded contribution principal less refunds and valid posted settlement principal. Not certified reconciliation, a market valuation or expected recovery. Outstanding principal is withheld if journal evidence does not match.</p>
 {q.isPending?<Loading/>:q.error?<ErrorNote error={q.error}/>:<><p>As of {dateTime(q.data.asOf)} · Unmatched contribution/settlement evidence {q.data.unmatchedCount}</p><dl className="details">{[['Gross contributed',q.data.grossContributionCents],['Refunded',q.data.refundCents],['Posted settlement principal',q.data.postedSettlementPrincipalCents],['Recorded outstanding principal',q.data.outstandingPrincipalCents],['Treasury balance',q.data.treasuryBalanceCents],['Reserve balance',q.data.reserveBalanceCents]].map(([label,value])=><div className="details-row" key={label}><dt>{label}</dt><dd>{usd(value)}</dd></div>)}</dl><button className="btn btn-secondary" type="button" disabled={q.isFetching} onClick={()=>void q.refetch()}>Refresh evidence</button></>}
 </Card>;
}
export function OperationsOverdue(){
 const [offset,setOffset]=useState(0),q=useQuery({queryKey:['operations-overdue',offset],queryFn:()=>readOperationsOverdue(offset),retry:false});
 return <Card title="Global overdue shipment queue"><ExportButtons report="overdue-shipments" name="Overdue shipments" build={() => overdueShipmentsReport()} /><p>Server effective schedule and Step lateness only. No browser-derived deadlines.</p>
 {q.isPending?<Loading/>:q.error?<ErrorNote error={q.error}/>:<><p>As of {dateTime(q.data.asOf)} · Results {q.data.items.length?offset+1:0}–{offset+q.data.items.length}</p><button type="button" className="btn btn-secondary" disabled={q.isFetching} onClick={()=>{if(offset===0)void q.refetch();else setOffset(0);}}>Refresh overdue queue</button>{q.data.items.length?<ul className="list">{q.data.items.map(x=><li key={x.shipmentId}><Link to={`/listings/${x.listingId}`}>{x.listingName}</Link> · {x.shipmentName}<p>{x.listingLate?'Listing late':'Listing not flagged late'} · Expected {dateTime(x.listingExpectedAt)} · Late Steps {x.lateStepCount} · Earliest late Step {dateTime(x.earliestLateStepAt)}</p><p>Listing {x.listingId} · Shipment {x.shipmentId}</p></li>)}</ul>:<Empty>No overdue shipments on this page.</Empty>}
 <button type="button" className="btn btn-secondary" disabled={offset===0||q.isFetching} onClick={()=>setOffset(Math.max(0,offset-100))}>Previous</button>{' '}<button type="button" className="btn btn-secondary" disabled={!q.data.hasMore||offset>=100000||q.isFetching} onClick={()=>setOffset(offset+100)}>Next</button></>}
 </Card>;
}
