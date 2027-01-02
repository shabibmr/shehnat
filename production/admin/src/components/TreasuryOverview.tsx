import {useState} from 'react';
import {useQuery} from '@tanstack/react-query';
import {financialOverview,readTreasuryActivity,validRange} from '../api/financialOverview';
import {Card,Empty,ErrorNote,Loading,Status} from './ui';
import {dateTime,humanize,usd} from '../lib/format';
import {readExposure} from '../api/adminReviewModels';
import {compareRecordedAmounts,protectedBalanceDiagnostic,recordedPrincipalDiagnostic} from '../lib/treasuryEvidence';
import {TreasurySettlementDiagnostics} from './TreasurySettlementDiagnostics';
import { ExportButtons } from './ExportButtons';
import { treasuryReport, treasuryActivityReport } from '../lib/reports';
export function TreasuryOverview(){
 const t=useQuery({queryKey:['treasury-overview'],queryFn:financialOverview.treasury,retry:false}),f=useQuery({queryKey:['financial-overview'],queryFn:financialOverview.financial,retry:false});
 const e=useQuery({queryKey:['treasury-exposure'],queryFn:readExposure,retry:false});
 const [diagnosticListing,setDiagnosticListing]=useState<string|null>(null);
 const [from,setFrom]=useState(''),[until,setUntil]=useState(''),[range,setRange]=useState<{from:string;until:string}|null>(null),[cursors,setCursors]=useState<(string|null)[]>([null]);
 const after=cursors[cursors.length-1]??null;
 const p=useQuery({queryKey:['treasury-activity',range,after],queryFn:()=>{if(!range)throw Error('Choose range');return readTreasuryActivity(range.from,range.until,after);},enabled:range!==null,retry:false});
 return <><Card title="Treasury and Reserve overview">
 <ExportButtons report="treasury-overview" name="Treasury and Reserve overview" build={() => treasuryReport()} />
 <p>Read-only ledger projections; not certified reconciliation. Gross executed contributions are historical flows; see recorded principal exposure separately. The reports have independent as-of times.</p>
 {t.isPending?<Loading/>:t.error?<ErrorNote error={t.error}/>:<><p>As of {dateTime(t.data.asOf)}</p><dl className="details">{[['Treasury ledger balance',t.data.treasuryBalanceCents],['Proposed requests',t.data.proposedRequestCents],['Approved requests',t.data.approvedRequestCents],['Gross executed Treasury contributions',t.data.grossExecutedContributionCents]].map(([label,value])=><div className="details-row" key={label}><dt>{label}</dt><dd>{usd(value)}</dd></div>)}</dl><ul className="list">{Object.entries(t.data.fundingStatuses).map(([status,count])=><li key={status}>{humanize(status)}: {count}</li>)}</ul></>}
 {f.isPending?<Loading/>:f.error?<ErrorNote error={f.error}/>:<><p>Financial ledger report as of {dateTime(f.data.asOf)} · <Status value={f.data.reconciliationStatus}/></p><dl className="details">{Object.entries(f.data.accountBalancesCents).map(([kind,value])=><div className="details-row" key={kind}><dt>{humanize(kind)}</dt><dd>{usd(value)}</dd></div>)}</dl><p>Only returned account kinds are shown; missing balances are not assumed zero.</p></>}
 <h3>Recorded report comparison</h3>
 <p>Separate server snapshots, not an atomic reconciliation. Equal amounts do not prove journal completeness or external cash. Differences can be caused by intervening postings and require investigation.</p>
 {t.isPending||f.isPending||e.isPending?<Loading/>:t.error||f.error||e.error?<ErrorNote error={t.error||f.error||e.error}/>:<>
 <p>Exposure as of {dateTime(e.data.asOf)}</p>
 <dl className="details">{[
 ['Treasury overview vs exposure',t.data.treasuryBalanceCents,e.data.treasuryBalanceCents],
 ['Treasury ledger report vs exposure',f.data.accountBalancesCents.treasury,e.data.treasuryBalanceCents],
 ['Reserve ledger report vs exposure',f.data.accountBalancesCents.reserve,e.data.reserveBalanceCents],
 ['Gross Treasury contributions vs exposure',t.data.grossExecutedContributionCents,e.data.grossContributionCents],
 ].map(([label,left,right])=>{const result=compareRecordedAmounts(left,right);return <div className="details-row" key={label}><dt>{label}</dt><dd>{result.state==='equal'?'Recorded amounts equal':result.state==='different'?'Different snapshots: '+usd(result.differenceCents):'Evidence unavailable'}</dd></div>})}</dl>
 <p>Unmatched principal evidence: {e.data.unmatchedCount}. Outstanding principal {usd(e.data.outstandingPrincipalCents)}.</p>
 <h3>Recorded balance and principal diagnostics</h3><p>Checks only reported values under the existing nonnegative protected-account invariant. A nonnegative balance or consistent arithmetic is not evidence of journal completeness, external bank cash, settlement approval or release certification. The financial report excludes external clearing; it is not a complete trial balance.</p>
 <dl className="details">{[
 ['Treasury overview balance',t.data.treasuryBalanceCents],['Treasury financial-report balance',f.data.accountBalancesCents.treasury],['Reserve financial-report balance',f.data.accountBalancesCents.reserve],['Treasury exposure-report balance',e.data.treasuryBalanceCents],['Reserve exposure-report balance',e.data.reserveBalanceCents]
 ].map(([label,value])=>{const result=protectedBalanceDiagnostic(value);return <div className="details-row" key={label}><dt>{label}</dt><dd>{result==='negative'?'Negative protected balance — investigate':result==='nonnegative'?'Reported balance nonnegative':'Evidence unavailable'}</dd></div>})}<div className="details-row"><dt>Recorded principal arithmetic</dt><dd>{humanize(recordedPrincipalDiagnostic(e.data))}</dd></div></dl>
 <p>Certified reconciliation requires separate authorized operator evidence.</p></>}
 <button type="button" className="btn btn-secondary" disabled={t.isFetching||f.isFetching||e.isFetching} onClick={()=>{void t.refetch();void f.refetch();void e.refetch();}}>Refresh balances</button>
 </Card><Card title="Treasury funding history"><p>Request creation date in UTC; end date exclusive, at most 366 days. Status is current, not historical as of the end date.</p>
 <form onSubmit={e=>{e.preventDefault();if(validRange(from,until)){setDiagnosticListing(null);setCursors([null]);setRange({from,until});}}}><label className="field"><span className="label">From (UTC)</span><input type="date" value={from} onChange={e=>setFrom(e.target.value)}/></label><label className="field"><span className="label">Until (exclusive, UTC)</span><input type="date" value={until} onChange={e=>setUntil(e.target.value)}/></label><button type="submit" className="btn btn-secondary" disabled={!validRange(from,until)||p.isFetching}>Load history</button></form>
 {range&&(p.isPending?<Loading/>:p.error?<ErrorNote error={p.error}/>:<><ExportButtons report="treasury-history" name="Treasury funding history" build={() => treasuryActivityReport(range.from, range.until)} /><p>{range.from} to {range.until} · As of {dateTime(p.data.asOf)}</p>{p.data.items.length?<ul className="list">{p.data.items.map(i=><li key={i.id}>{dateTime(i.createdAt)} · {humanize(i.requestType)} · <Status value={i.status}/> · {usd(i.amountCents)}<div className="muted">Listing {i.listingId} · Request {i.id}</div><button type="button" className="btn btn-secondary" disabled={p.isFetching} onClick={()=>setDiagnosticListing(i.listingId)}>Settlement diagnostics</button></li>)}</ul>:<Empty>No requests on this page.</Empty>}<button type="button" className="btn btn-secondary" disabled={cursors.length===1||p.isFetching} onClick={()=>setCursors(prev=>prev.slice(0,-1))}>Previous</button>{' '}<button type="button" className="btn btn-secondary" disabled={!p.data.nextCursor||p.isFetching||cursors.includes(p.data.nextCursor)} onClick={()=>{if(p.data.nextCursor)setCursors(prev=>[...prev,p.data.nextCursor]);}}>Next</button></>)}
 </Card>{diagnosticListing&&<TreasurySettlementDiagnostics key={diagnosticListing} listingId={diagnosticListing}/>}</>;
}
