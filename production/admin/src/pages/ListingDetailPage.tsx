import { ShipmentOperations } from '../components/ShipmentOperations';
import { ListingFundingReview } from '../components/ListingFundingReview';
import { useQuery } from '@tanstack/react-query';
import { isDealStaff } from '../api/deals';
import { overrun } from '../api/overrun';
import { DealMoney } from '../components/DealEscrow';
import { Link, useParams } from 'react-router';
import { api } from '../api/endpoints';
import { useMe } from '../auth/auth';
import { usd } from '../lib/format';
import { ListingPlanView } from '../components/ListingPlanView';
import { Card, ErrorNote, Loading, Page, Status } from '../components/ui';
import { ExportButtons } from '../components/ExportButtons';
import { listingReport } from '../lib/reports';

export function ListingDetailPage() {
  const { id = '' } = useParams();
  const canInvest = useMe().permissions.includes('treasury.manage');
  const cap = useQuery({ queryKey: ['overrun-capabilities'], queryFn: overrun.capabilities, retry: false });
  const dealStaff = !cap.error && isDealStaff(cap.data);
  const q = useQuery({ queryKey: ['staff-listing', id], queryFn: () => api.staffListing(id) });
  return (
    <Page
      title={q.data?.plan?.name ?? 'Listing'}
      actions={
        <>
          {canInvest && q.data?.listing.status === 'live' && <Link className="btn btn-primary" to={`/investments?listing=${id}`}>Add investment</Link>}
          <Link className="btn btn-secondary" to={dealStaff ? '/opportunities/all' : '/listings'}>
            Back to listings
          </Link>
        </>
      }
    >
      {q.isPending ? <Loading /> : q.error ? <ErrorNote error={q.error} /> : <><ExportButtons report="listing-plan" name="Listing plan" entityId={id} build={() => listingReport(id)} />{q.data.shareholder?.shareholderListing&&<Card title="Shareholder review"><Status value="shareholder_listing"/>{q.data.shareholder.managerShareholder&&<p>Deal Broker: Shareholder</p>}<p>{q.data.shareholder.waiverRequested?(q.data.shareholder.financialExecutionEnabled?'Waiver authorized · not funded':'Waiver authorized · execution blocked'):'Deposit waiver not requested'}</p></Card>}{q.data.approvedShareholder&&<Card title="Approved Shareholder terms"><Status value="shareholder_listing"/><p>{q.data.approvedShareholder.deposit_waived?'Deposit waived · locked':'Deposit required · locked'}</p>{q.data.approvedShareholder.deposit_waived&&<><p>Stand-in: {(q.data.approvedShareholder.stand_in_bps??0)/100}%</p><p>Treasury principal: {usd(q.data.approvedShareholder.stand_in_cents)}</p><p>{q.data.approvedShareholder.stand_in_refunded?'Treasury contribution refunded':q.data.approvedShareholder.stand_in_funded?'Treasury contribution recorded':'Treasury contribution not recorded'}</p></>}</Card>}<ListingPlanView detail={q.data} />{dealStaff&&<DealMoney id={id}/>}<ListingFundingReview listingId={q.data.listing.id} status={q.data.listing.status}/>{q.data.listing.status==='live'&&q.data.shipments?.map(shipment=><ShipmentOperations key={shipment.id} shipment={shipment}/>)}</>}
    </Page>
  );
}
