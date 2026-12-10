import { useQuery } from '@tanstack/react-query';
import { Link, useParams } from 'react-router';
import { api } from '../api/endpoints';
import { ListingPlanView } from '../components/ListingPlanView';
import { Card, ErrorNote, Loading, Page, Status } from '../components/ui';

export function ListingDetailPage() {
  const { id = '' } = useParams();
  const q = useQuery({ queryKey: ['staff-listing', id], queryFn: () => api.staffListing(id) });
  return (
    <Page
      title={q.data?.plan?.name ?? 'Listing'}
      actions={
        <Link className="btn btn-secondary" to="/listings">
          Back to listings
        </Link>
      }
    >
      {q.isPending ? <Loading /> : q.error ? <ErrorNote error={q.error} /> : <>{q.data.shareholder?.shareholderListing&&<Card title="Shareholder review"><Status value="shareholder_listing"/>{q.data.shareholder.managerShareholder&&<p>Deal Broker: Shareholder</p>}<p>{q.data.shareholder.waiverRequested?'Waiver authorized · execution blocked':'Deposit waiver not requested'}</p></Card>}{q.data.approvedShareholder&&<Card title="Approved Shareholder terms"><Status value="shareholder_listing"/><p>{q.data.approvedShareholder.deposit_waived?'Deposit waived · locked':'Deposit required · locked'}</p>{q.data.approvedShareholder.deposit_waived&&<><p>Stand-in: {(q.data.approvedShareholder.stand_in_bps??0)/100}%</p><p>Treasury principal: {q.data.approvedShareholder.stand_in_cents??'Unavailable'} cents</p><p>{q.data.approvedShareholder.stand_in_funded?'Treasury contribution recorded':'Treasury contribution not recorded'}</p></>}</Card>}<ListingPlanView detail={q.data} /></>}
    </Page>
  );
}
