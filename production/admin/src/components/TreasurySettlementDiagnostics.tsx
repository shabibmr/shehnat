import {useState} from 'react';
import {useQuery} from '@tanstack/react-query';
import {useMe} from '../auth/auth';
import {readSettlementDiagnostics} from '../api/settlementDiagnostics';
import {Card,Empty,ErrorNote,Loading} from './ui';
import {dateTime,usd,humanize} from '../lib/format';
import { ExportButtons } from './ExportButtons';
import { settlementDiagnosticsReport } from '../lib/reports';
export function TreasurySettlementDiagnostics({listingId}:{listingId:string}){
 const me=useMe(),[cursors,setCursors]=useState<(number|null)[]>([null]);
 const before=cursors[cursors.length-1]??null;
 const q=useQuery({queryKey:['treasury-settlement-diagnostics',me.id,listingId,before],queryFn:()=>readSettlementDiagnostics(listingId,before),retry:false});
 return <Card title="Recorded settlement diagnostic history">
 <ExportButtons report="settlement-diagnostics" name="Settlement diagnostics" entityId={listingId} build={() => settlementDiagnosticsReport(listingId)} />
 <p>Aggregate evidence captured by a trusted operator. An examined diagnostic is not a financial approval or proof of current journal freshness. No settlement approval, calculation, review mutation or posting is available here.</p>
 {q.isPending?<Loading/>:q.error?<ErrorNote error={q.error}/>:<>
 {q.data.items.length?<ul className="list">{q.data.items.map(x=><li key={x.id}><strong>Revision {x.revision} · {dateTime(x.capturedAt)}</strong><p>Listing version {x.listingVersion} · {humanize(x.listingStatus)} · Diagnostic disposition: {x.reviewDisposition?humanize(x.reviewDisposition):'Not examined'}</p><p>Capital {usd(x.capitalCents)} · Refunds {usd(x.refundCents)} · Receipts {usd(x.receiptCents)} · Expenses {usd(x.expenseCents)} · Escrow {usd(x.escrowCents)}</p><p>Rule {x.financialRuleVersionId} · Recorded rule status {humanize(x.ruleStatus)} · Listing version ID {x.listingVersionId}</p><p className="mono">Evidence hash {x.evidenceHash}</p></li>)}</ul>:<Empty>No recorded diagnostics for this listing.</Empty>}
 <button type="button" className="btn btn-secondary" disabled={q.isFetching||cursors.length===1} onClick={()=>setCursors(prev=>prev.slice(0,-1))}>Previous</button>{' '}
 <button type="button" className="btn btn-secondary" disabled={q.isFetching||q.data.nextBefore===null} onClick={()=>{if(q.data.nextBefore!==null)setCursors(prev=>[...prev,q.data.nextBefore]);}}>Next</button>{' '}
 <button type="button" className="btn btn-secondary" disabled={q.isFetching} onClick={()=>void q.refetch()}>Refresh evidence</button></>}
 </Card>;
}
