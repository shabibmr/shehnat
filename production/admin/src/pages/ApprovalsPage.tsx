import { useState } from 'react';
import { validReviewerSelection } from '../lib/reviewPolicy';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { Link } from 'react-router';
import { api, reviewPath, subjectLabel, type ApprovalRequest } from '../api/endpoints';
import { useMe } from '../auth/auth';
import { Empty, ErrorNote, Loading, Page, Status } from '../components/ui';

export function ApprovalsPage() {
  const me = useMe();
  const qc = useQueryClient();
  const q = useQuery({ queryKey: ['approvals'], queryFn: api.approvals });

  const [selection, setSelection] = useState<{id:string;version:number}|null>(null);
  const [reviewer,setReviewer] = useState('');
  const [reason,setReason] = useState('');
  const selectedRequest = q.data?.items.find(r=>r.id===selection?.id && r.version===selection?.version);
  const reviewers = useQuery({queryKey:['eligible-reviewers',selection?.id,selection?.version],queryFn:()=>api.eligibleReviewers(selection!.id),enabled:Boolean(selectedRequest),retry:false});
  const openPicker = (r:ApprovalRequest) => {setSelection({id:r.id,version:r.version});setReviewer('');setReason('');};
  const closePicker = () => {setSelection(null);setReviewer('');setReason('');};
  const assign = useMutation({
    mutationFn: (v:{request:ApprovalRequest;assigneeId:string;reason?:string}) => api.assign(v.request.id,v.request.version,v.assigneeId,v.reason),
    onSuccess:closePicker,
    onSettled: async()=>{await qc.invalidateQueries({queryKey:['approvals']});await qc.invalidateQueries({queryKey:['eligible-reviewers']});},
  });
  const unassign = useMutation({
    mutationFn: (r: ApprovalRequest) => api.unassign(r.id, r.version),
    onSettled: () => qc.invalidateQueries({ queryKey: ['approvals'] }),
  });
  const busy = assign.isPending || unassign.isPending || q.isFetching;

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
      {selection && <section className="card" aria-label="Assign reviewer">
        <h2 className="section-title">Assign eligible reviewer</h2>
        {!selectedRequest ? <p role="alert">The request changed. Close this form and select the current request again.</p> : reviewers.isPending ? <Loading/> : reviewers.error ? <ErrorNote error={reviewers.error}/> : <>
          <label className="field"><span className="label">Reviewer</span><select value={reviewer} disabled={busy || reviewers.isFetching} onChange={e=>setReviewer(e.target.value)}><option value="">Select reviewer</option>{reviewers.data.items.map(item=><option key={item.id} value={item.id} disabled={item.id===selectedRequest.assigned_to}>{item.email}{item.id===me.id?' (you)':''}</option>)}</select></label>
          {reviewers.data.hasMore && <p className="muted">Only the first 100 eligible reviewers are available here.</p>}
          <label className="field"><span className="label">Assignment reason (optional)</span><textarea value={reason} maxLength={1000} disabled={busy} onChange={e=>setReason(e.target.value)}/></label>
          <button type="button" className="btn btn-primary" disabled={busy||reviewers.isFetching||!validReviewerSelection(reviewers.data.items,reviewer,selectedRequest.assigned_to)||reason.trim().length>1000} onClick={()=>assign.mutate({request:selectedRequest,assigneeId:reviewer,reason:reason.trim()||undefined})}>Confirm assignment</button>
        </>}
        <button type="button" className="btn btn-secondary" disabled={assign.isPending} onClick={closePicker}>Close</button>
      </section>}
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
                const label = `${subjectLabel(r.subject_type)} ${r.id}`;
                return (
                  <tr key={r.id}>
                    <td>{subjectLabel(r.subject_type)}</td>
                    <td>
                      <Status value={r.status} />
                    </td>
                    <td>{mine ? 'You' : r.assigned_to ? 'Another reviewer' : 'Unassigned'}</td>
                    <td className="mono" style={{overflowWrap:'anywhere'}}>{r.id}</td>
                    <td className="row-actions">
                      {!r.assigned_to && (
                        <button type="button" className="btn btn-secondary btn-sm" disabled={busy} onClick={() => assign.mutate({request:r,assigneeId:me.id})} aria-label={`Assign ${label} to me`}>
                          Assign to me
                        </button>
                      )}
                      {r.status==='pending' && r.subject_type!=='treasury_funding' && (!r.assigned_to || mine || me.canReopenRegistrations===true) && <button type="button" className="btn btn-secondary btn-sm" disabled={busy} onClick={()=>openPicker(r)} aria-label={`Assign eligible reviewer: ${label}`}> {r.assigned_to?'Reassign':'Assign reviewer'} </button>}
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
