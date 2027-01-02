import { useState } from 'react';
import { type AssignmentFilter } from '../lib/reviewQueueFilter';
import { approvalQueuePage, brokerQueueTypes, queueSubjectTypes, type QueueCursor, type QueueScope } from '../api/approvalQueue';
import { dateTime } from '../lib/format';
import '../styles/review-queue.css';
import { validReviewerSelection } from '../lib/reviewPolicy';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { Link, useSearchParams } from 'react-router';
import { api, reviewPath, subjectLabel, type ApprovalRequest } from '../api/endpoints';
import { useMe } from '../auth/auth';
import { Empty, ErrorNote, Loading, Page, Status } from '../components/ui';
import { ExportButtons } from '../components/ExportButtons';
import { reviewQueueReport } from '../lib/reports';

export function ApprovalsPage({scope}:{scope?:QueueScope}) {
  const me = useMe();
  const qc = useQueryClient();
  // ?type= lets another page open the queue already filtered.
  const requested = useSearchParams()[0].get('type');
  const [typeFilter, setTypeFilter] = useState<string>(() => queueSubjectTypes.find(type => type === requested) ?? '');
  const [assignmentFilter, setAssignmentFilter] = useState<AssignmentFilter>('all');
  const [cursors, setCursors] = useState<(QueueCursor|null)[]>([null]);
  const cursor = cursors[cursors.length-1] ?? null;
  const q = useQuery({queryKey:['approvals','page',me.id,typeFilter,assignmentFilter,cursor,...(scope?[scope]:[])],
    queryFn:()=>approvalQueuePage(typeFilter,assignmentFilter,cursor,scope),retry:false});
  const visibleRows = q.data?.items ?? [];
  const [selection, setSelection] = useState<{id:string;version:number}|null>(null);
  const [reviewer,setReviewer] = useState('');
  const [reason,setReason] = useState('');
  const selectedRequest = q.data?.items.find(r=>r.id===selection?.id && r.version===selection?.version);
  const reviewers = useQuery({queryKey:['eligible-reviewers',selection?.id,selection?.version],queryFn:()=>api.eligibleReviewers(selection!.id),enabled:Boolean(selectedRequest),retry:false});
  const openPicker = (r:ApprovalRequest) => {setSelection({id:r.id,version:r.version});setReviewer('');setReason('');};
  const closePicker = () => {setSelection(null);setReviewer('');setReason('');};
  const resetPage = () => { setCursors([null]); closePicker(); };
  const assign = useMutation({
    mutationFn: (v:{request:ApprovalRequest;assigneeId:string;reason?:string}) => api.assign(v.request.id,v.request.version,v.assigneeId,v.reason),
    onSuccess:resetPage,
    onSettled: async()=>{await qc.invalidateQueries({queryKey:['approvals']});await qc.invalidateQueries({queryKey:['eligible-reviewers']});await qc.invalidateQueries({queryKey:['staff-notifications',me.id]});},
  });
  const unassign = useMutation({
    mutationFn: (r: ApprovalRequest) => api.unassign(r.id, r.version),
    onSuccess:resetPage,
    onSettled: () => qc.invalidateQueries({ queryKey: ['approvals'] }),
  });
  const busy = assign.isPending || unassign.isPending || q.isFetching;

  return (
    <Page
      title={scope === 'broker' ? 'Pending broker approvals' : 'Review queue'}
      actions={
        <button type="button" className="btn btn-secondary" onClick={() => { resetPage(); void qc.invalidateQueries({queryKey:['approvals']}); }} disabled={busy}>
          {q.isFetching ? 'Refreshing…' : 'Refresh'}
        </button>
      }
    >
      <p className="muted">{scope === 'broker' ? 'Pending Deal Broker approvals you are eligible to review: registrations, identity checks and renewals, and listings.' : 'Pending approvals you are eligible to review.'} Oldest first. Assign one to yourself to open it.</p>
      <section className="card review-queue-filters" aria-label="Review queue filters">
        <label className="field"><span className="label">Request type</span>
          <select value={typeFilter} onChange={e => { setTypeFilter(e.target.value); resetPage(); }}>
            <option value="">All types</option>
            {(scope === 'broker' ? brokerQueueTypes : queueSubjectTypes).map(type => <option key={type} value={type}>{subjectLabel(type)}</option>)}
          </select>
        </label>
        <label className="field"><span className="label">Assignment</span>
          <select value={assignmentFilter} onChange={e => {
            const value = e.target.value;
            if (value === 'all' || value === 'mine' || value === 'unassigned' || value === 'other') {
              setAssignmentFilter(value); resetPage();
            }
          }}>
            <option value="all">All assignments</option><option value="mine">Assigned to me</option>
            <option value="unassigned">Unassigned</option><option value="other">Other reviewer</option>
          </select>
        </label>
        <button type="button" className="btn btn-secondary" onClick={() => { setTypeFilter(''); setAssignmentFilter('all'); resetPage(); }}>Clear filters</button>
        {q.data && !q.error && <p className="muted review-queue-count" role="status">Page {cursors.length} · {visibleRows.length} requests.{q.data.hasMore ? ' More requests are available.' : ' End of queue.'}</p>}
      </section>
      <ExportButtons report="review-queue" name={scope === 'broker' ? 'Pending broker approvals' : 'Review queue'} build={() => reviewQueueReport(typeFilter, assignmentFilter, me.id, scope)} />
      {assign.error && <ErrorNote error={assign.error} />}
      {selection && <section className="card" aria-label="Assign reviewer">
        <h2 className="section-title">Assign eligible reviewer</h2>
        {!selectedRequest ? <p role="alert">The request changed. Close this form and select the current request again.</p> : reviewers.isPending ? <Loading/> : reviewers.error ? <ErrorNote error={reviewers.error}/> : <>
          <label className="field"><span className="label">Reviewer</span><select value={reviewer} disabled={busy || reviewers.isFetching} onChange={e=>setReviewer(e.target.value)}><option value="">Select reviewer</option>{reviewers.data.items.map(item=><option key={item.id} value={item.id} disabled={item.id===selectedRequest.assigned_to}>{item.username??item.email}{item.id===me.id?' (you)':''}</option>)}</select></label>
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
      ) : !visibleRows.length ? (
        <Empty>No requests match these filters on this page.</Empty>
      ) : (
        <div className="table-wrap">
          <table className="table">
            <thead>
              <tr>
                <th scope="col">Type</th>
                <th scope="col">Applicant</th>
                <th scope="col">Requested (UTC)</th>
                <th scope="col">Step</th>
                <th scope="col">Status</th>
                <th scope="col">Assigned to</th>
                <th scope="col">Request</th>
                <th scope="col">
                  <span className="visually-hidden">Actions</span>
                </th>
              </tr>
            </thead>
            <tbody>
              {visibleRows.map((r) => {
                const mine = r.assigned_to === me.id;
                const path = reviewPath(r);
                const label = `${subjectLabel(r.subject_type)} ${r.id}`;
                return (
                  <tr key={r.id}>
                    <td>{subjectLabel(r.subject_type)}</td>
                    <td>{r.applicant_name ?? "—"}</td>
                    <td>{dateTime(r.requested_at)}</td>
                    <td>{r.step_name}</td>
                    <td>
                      <Status value={r.status} />
                    </td>
                    <td>{mine ? 'You' : r.assigned_to ? 'Another reviewer' : 'Unassigned'}</td>
                    <td><bdi className="mono review-queue-id" dir="ltr">{r.id}</bdi></td>
                    <td className="row-actions">
                      {r.subject_type!=='treasury_funding' && !r.assigned_to && (
                        <button type="button" className="btn btn-secondary btn-sm" disabled={busy} onClick={() => assign.mutate({request:r,assigneeId:me.id})} aria-label={`Assign ${label} to me`}>
                          Assign to me
                        </button>
                      )}
                      {r.status==='pending' && r.subject_type!=='treasury_funding' && (!r.assigned_to || mine || me.canReopenRegistrations===true) && <button type="button" className="btn btn-secondary btn-sm" disabled={busy} onClick={()=>openPicker(r)} aria-label={`Assign eligible reviewer: ${label}`}> {r.assigned_to?'Reassign':'Assign reviewer'} </button>}
                      {mine && r.subject_type!=='treasury_funding' && (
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
      {q.data && !q.error && <div className="review-queue-filters" aria-label="Queue pagination">
        <button type="button" className="btn btn-secondary" disabled={busy||cursors.length===1} onClick={()=>{closePicker();setCursors(c=>c.slice(0,-1));}}>Previous page</button>
        <button type="button" className="btn btn-secondary" disabled={busy||!q.data.nextCursor} onClick={()=>{const next=q.data.nextCursor;if(next){closePicker();setCursors(c=>[...c,next]);}}}>Next page</button>
      </div>}
    </Page>
  );
}
