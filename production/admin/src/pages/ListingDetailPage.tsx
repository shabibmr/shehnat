import { useQuery } from '@tanstack/react-query';
import { Link, useParams } from 'react-router';
import { api } from '../api/endpoints';
import { ListingPlanView } from '../components/ListingPlanView';
import { ErrorNote, Loading, Page } from '../components/ui';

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
      {q.isPending ? <Loading /> : q.error ? <ErrorNote error={q.error} /> : <ListingPlanView detail={q.data} />}
    </Page>
  );
}
