import {useQuery} from '@tanstack/react-query';
import {useMe} from '../auth/auth';
import {readFunding} from '../api/fundingReconciliation';
import {CancellationReviewPanel} from './CancellationWorkspace';
import {usd} from '../lib/format';
import {Card,ErrorNote,Loading,Status} from './ui';
function Funding({listingId}:{listingId:string}){
 const q=useQuery({queryKey:['listing-funding-reconciliation',listingId],queryFn:()=>readFunding(listingId),retry:false});
 return <Card title="Funding reconciliation and cancellation review">
 <p>Funding-only diagnostic. It does not certify refund eligibility, original-source destination or full ledger reconciliation.</p>
 {q.isPending?<Loading/>:q.error?<ErrorNote error={q.error}/>:<>
 <p>Listing status: <Status value={q.data.status}/></p>
 <dl className="details"><div className="details-row"><dt>Net contributed</dt><dd>{usd(q.data.netContributedCents)}</dd></div><div className="details-row"><dt>Escrow ledger balance</dt><dd>{usd(q.data.escrowBalanceCents)}</dd></div><div className="details-row"><dt>Contributions</dt><dd>{q.data.contributionCount}</dd></div><div className="details-row"><dt>Unmatched contributions</dt><dd>{q.data.unmatchedContributionCount}</dd></div><div className="details-row"><dt>Funding-only balance matches</dt><dd>{q.data.fundingOnlyBalanceMatches===null?'Not applicable / unavailable':q.data.fundingOnlyBalanceMatches?'Yes':'No'}</dd></div></dl>
 <button type="button" className="btn btn-secondary" disabled={q.isFetching} onClick={()=>void q.refetch()}>Refresh funding evidence</button></>}
 <p>Cancellation requires separate authorized request and independent owner review. The existing execution command refunds only the original contribution accounts, subject to server restrictions and exact escrow checks. Review restricted cancellation request and original-source receipts in the separate panel.</p>
 </Card>;
}
export function ListingFundingReview({listingId,status}:{listingId:string;status:string}){
 const me=useMe();return me.permissions.includes('treasury.manage')&&['approved','live','cancelled','completed'].includes(status)?<>{me.canReopenRegistrations===true&&<Funding key={me.id+':'+listingId} listingId={listingId}/>}<CancellationReviewPanel key={me.id+':cancellation:'+listingId} listingId={listingId}/></>:null;
}
