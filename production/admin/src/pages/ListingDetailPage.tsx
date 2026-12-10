import { useQuery } from '@tanstack/react-query';
import { Link, useParams } from 'react-router';
import { api } from '../api/endpoints';
import { Card, Details, ErrorNote, Loading, Page } from '../components/ui';

// The staff listing detail (terms, shipments, items, steps) is shown
// generically until its response shape is typed.
export function ListingDetailPage() {
  const { id = '' } = useParams();
  const q = useQuery({ queryKey: ['staff-listing', id], queryFn: () => api.staffListing(id) });
  return (
    <Page
      title="Listing"
      actions={
        <Link className="btn btn-secondary" to="/listings">
          Back to listings
        </Link>
      }
    >
      {q.isPending ? (
        <Loading />
      ) : q.error ? (
        <ErrorNote error={q.error} />
      ) : (
        <Card>
          <Details data={q.data} />
        </Card>
      )}
    </Page>
  );
}
