import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { Link } from 'react-router';
import { api, reviewPath, subjectLabel, type ApprovalRequest } from '../api/endpoints';
import { useMe } from '../auth/auth';
import { Empty, ErrorNote, Loading, Page, Status } from '../components/ui';

export function ApprovalsPage() {
  const me = useMe();
  const qc = useQueryClient();
  const q = useQuery({ queryKey: ['approvals'], queryFn: api.approvals });

  const assign = useMutation({
    mutationFn: (r: ApprovalRequest) => api.assign(r.id, r.version, me.id),
    onSettled: () => qc.invalidateQueries({ queryKey: ['approvals'] }),
  });
  const unassign = useMutation({
    mutationFn: (r: ApprovalRequest) => api.unassign(r.id, r.version),
    onSettled: () => qc.invalidateQueries({ queryKey: ['approvals'] }),
  });
  const busy = assign.isPending || unassign.isPending;

  return (
    <Page
      title="Review queue"
      actions={
        <button type="button" className="btn btn-secondary" onClick={() => void q.refetch()} disabled={q.isFetching}>
          {q.isFetching ? 'Refreshing…' : 'Refresh'}
        </button>
      }
    >
      <p className="muted">Pending approvals you are eligible to review, oldest first. Assign one to yourself to open it.</p>
      {assign.error && <ErrorNote error={assign.error} />}
      {unassign.error && <ErrorNote error={unassign.error} />}
      {q.isPending ? (
        <Loading />
      ) : q.error ? (
        <ErrorNote error={q.error} />
      ) : !q.data.items.length ? (
        <Empty>Nothing is waiting for review.</Empty>
      ) : (
        <div className="table-wrap">
          <table className="table">
            <thead>
              <tr>
                <th scope="col">Type</th>
                <th scope="col">Status</th>
                <th scope="col">Assigned to</th>
                <th scope="col">Request</th>
                <th scope="col">
                  <span className="visually-hidden">Actions</span>
                </th>
              </tr>
            </thead>
            <tbody>
              {q.data.items.map((r) => {
                const mine = r.assigned_to === me.id;
                const path = reviewPath(r);
                const label = `${subjectLabel(r.subject_type)} ${r.id.slice(0, 8)}`;
                return (
                  <tr key={r.id}>
                    <td>{subjectLabel(r.subject_type)}</td>
                    <td>
                      <Status value={r.status} />
                    </td>
                    <td>{mine ? 'You' : r.assigned_to ? 'Another reviewer' : 'Unassigned'}</td>
                    <td className="mono">{r.id.slice(0, 8)}</td>
                    <td className="row-actions">
                      {!r.assigned_to && (
                        <button type="button" className="btn btn-secondary btn-sm" disabled={busy} onClick={() => assign.mutate(r)} aria-label={`Assign ${label} to me`}>
                          Assign to me
                        </button>
                      )}
                      {mine && (
                        <button type="button" className="btn btn-ghost btn-sm" disabled={busy} onClick={() => unassign.mutate(r)} aria-label={`Unassign ${label}`}>
                          Unassign
                        </button>
                      )}
                      {mine && path && (
                        <Link className="btn btn-primary btn-sm" to={path} aria-label={`Open review: ${label}`}>
                          Open review
                        </Link>
                      )}
                      {mine && !path && <span className="muted">Not available in Admin yet</span>}
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      )}
    </Page>
  );
}
