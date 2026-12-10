import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { Link, useNavigate, useParams } from 'react-router';
import { api, type DecisionAction } from '../api/endpoints';
import { Card, DecisionForm, Empty, ErrorNote, Loading, Page, Status } from '../components/ui';
import { dateTime, usd } from '../lib/format';

export function ListingReviewPage() {
  const { id = '' } = useParams();
  const navigate = useNavigate();
  const qc = useQueryClient();
  const q = useQuery({ queryKey: ['listing-review', id], queryFn: () => api.listingReview(id) });

  const decide = useMutation({
    mutationFn: (v: { action: DecisionAction; reason?: string }) =>
      api.listingDecision(id, { version: q.data!.version, ...v }),
    onSuccess: async () => {
      await qc.invalidateQueries({ queryKey: ['approvals'] });
      await qc.invalidateQueries({ queryKey: ['staff-listings'] });
      navigate('/approvals');
    },
  });

  if (q.isPending) return <Page title="Listing review"><Loading /></Page>;
  if (q.error) return <Page title="Listing review"><ErrorNote error={q.error} /></Page>;
  const r = q.data;

  return (
    <Page
      title="Listing review"
      actions={
        <Link className="btn btn-secondary" to={`/listings/${r.listingId}`}>
          View listing
        </Link>
      }
    >
      <p className="muted">
        Revision {r.revision}. Final approval needs an effective financial rule and an acceptable market assessment, and
        creates the listing's escrow account.
      </p>
      <Card title="Market assessments">
        {!r.assessments.length ? (
          <Empty>No market assessment recorded yet. Approval will be refused until one is accepted.</Empty>
        ) : (
          <div className="table-wrap">
            <table className="table">
              <thead>
                <tr>
                  <th scope="col">Outcome</th>
                  <th scope="col" className="num">Market price</th>
                  <th scope="col">Assessment</th>
                  <th scope="col">Recorded</th>
                </tr>
              </thead>
              <tbody>
                {r.assessments.map((a) => (
                  <tr key={a.id}>
                    <td><Status value={a.outcome} /></td>
                    <td className="num">{usd(a.market_price_cents)}</td>
                    <td>{a.assessment ?? '—'}</td>
                    <td>{dateTime(a.created_at)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
        <p className="muted small">Recording an assessment from Admin is not built yet.</p>
      </Card>
      <Card title="Decision">
        <DecisionForm
          pending={decide.isPending}
          error={decide.error ?? undefined}
          onSubmit={(action, reason) => decide.mutate({ action, reason })}
        />
      </Card>
    </Page>
  );
}
