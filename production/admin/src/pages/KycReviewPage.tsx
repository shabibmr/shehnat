import {snapshotText} from '../lib/snapshot';
import { useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { useNavigate, useParams } from 'react-router';
import { useClearDrafts, useDraft } from '../lib/draft';
import { api, type KycSubmission } from '../api/endpoints';
import { useCountryName } from '../api/reference';
import { Card, DecisionForm, Details, Empty, ErrorNote, Loading, Page, Status } from '../components/ui';
import { bytes, dateTime, humanize } from '../lib/format';
import { openBlob } from '../lib/openBlob';
import { EvidencePreview } from '../components/EvidencePreview';
import { ApprovalHistory } from '../components/ApprovalHistory';

type CheckType = 'identity' | 'address' | 'sanctions';
type CheckResult = 'pass' | 'fail' | 'review';

const idTypes: Record<string, string> = {
  passport: 'Passport',
  national_id: 'National ID card',
  drivers_licence: "Driver's licence",
  residence_permit: 'Residence permit',
};

// Fields shown above, plus ones that are not useful to a reviewer.
const knownFields = new Set([
  'version',
  'dateOfBirth',
  'nationalityId',
  'residenceId',
  'occupation',
  'sourceOfFunds',
  'idType',
  'idNumber',
  'idExpiryDate',
  'documentVersionIds',
  'acknowledged',
]);

function extraFields(s: KycSubmission): Record<string, unknown> {
  return Object.fromEntries(Object.entries(s).filter(([k]) => !knownFields.has(k)));
}

export function KycReviewPage() {
  const { id = '' } = useParams();
  const navigate = useNavigate();
  const qc = useQueryClient();
  const clearDrafts = useClearDrafts();
  const key = ['kyc', id];
  const q = useQuery({ queryKey: key, queryFn: () => api.kycReview(id) });
  const countryName = useCountryName();

  const [checkType, setCheckType] = useState<CheckType>('identity');
  const [result, setResult] = useState<CheckResult>('pass');
  const [notes, setNotes] = useDraft(`kyc:${id}:checkNotes`);
  const [lookupReference, setLookupReference] = useDraft(`kyc:${id}:sanctionsReference`);
  const isSanctions = checkType === 'sanctions';
  const checkDetails = isSanctions ? { lookupReference: lookupReference.trim() } : { notes: notes.trim() };
  const hasCheckDetails = (isSanctions ? lookupReference : notes).trim().length > 0;
  const [docError, setDocError] = useState<unknown>(null);

  const addCheck = useMutation({
    mutationFn: () => api.kycCheck(id, { version: q.data!.version, checkType, result, ...checkDetails }),
    onSuccess: () => {
      if (isSanctions) setLookupReference('');
      else setNotes('');
    },
    onSettled: () => qc.invalidateQueries({ queryKey: key }),
  });
  const decide = useMutation({
    mutationFn: (v: { action: 'approve' | 'reject' | 'return'; reason?: string }) =>
      api.kycDecision(id, { version: q.data!.version, ...v }),
    onSuccess: async () => {
      await qc.invalidateQueries({ queryKey: ['approvals'] });
      clearDrafts(`kyc:${id}`);
      navigate('/approvals');
    },
  });

  if (q.isPending) return <Page title="Identity review"><Loading /></Page>;
  if (q.error) return <Page title="Identity review"><ErrorNote error={q.error} /></Page>;
  const k = q.data;
  const checkPending = addCheck.isPending || decide.isPending || q.isFetching;
  const checkDisabled = !hasCheckDetails || checkPending;
  const renewal = k.applicationType === 'kyc_renewal';

  return (
    <Page title={`${renewal ? 'Identity renewal' : 'Identity review'}: ${k.displayName ?? 'Unnamed applicant'}`}>
      <p className="muted">
        Application revision {k.revision}. Every view and document download is recorded in the audit log.
      </p>
      {renewal && (
        <p className="muted">
          Approving replaces the identity details on record. Rejecting or returning leaves the current approval as it is.
        </p>
      )}
      <div className="grid-2">
        <Card title="Submitted details">
          <dl className="details">
            {[
              ['Date of birth', snapshotText(k.submission.dateOfBirth) ?? '—'],
              ['Nationality', countryName(snapshotText(k.submission.nationalityId))],
              ['Country of residence', countryName(snapshotText(k.submission.residenceId))],
              ['Occupation', snapshotText(k.submission.occupation) ?? '—'],
              ['Source of funds', snapshotText(k.submission.sourceOfFunds) ?? '—'],
              ['ID type', idTypes[snapshotText(k.submission.idType) ?? ''] ?? humanize(snapshotText(k.submission.idType))],
              ['ID number', snapshotText(k.submission.idNumber) ?? '—'],
              ['ID valid until', snapshotText(k.submission.idExpiryDate) ?? '—'],
              ...(renewal ? [['Current approved ID valid until', k.previousExpiryDate ?? 'Not recorded']] : []),
              ['Declaration accepted', k.submission.acknowledged === true ? 'Yes' : 'No'],
            ].map(([label, value]) => (
              <div key={label} className="details-row">
                <dt>{label}</dt>
                <dd>{value}</dd>
              </div>
            ))}
          </dl>
          {Object.keys(extraFields(k.submission)).length > 0 && (
            <>
              <p className="label">Other submitted fields</p>
              <Details data={extraFields(k.submission)} />
            </>
          )}
        </Card>
        <Card title="Documents">
          {docError !== null && <ErrorNote error={docError} />}
          {!k.documents.length ? (
            <Empty>No clean documents are linked to this revision.</Empty>
          ) : (
            <ul className="list">
              {k.documents.map((d) => (
                <li key={d.id} className="list-row review-evidence-row">
                  <span className="review-evidence-label">
                    {humanize(d.document_type)}
                    <span className="muted"> · {d.mime_type} · {bytes(d.size_bytes)}</span>
                  </span>
                  <EvidencePreview key={`${id}:${k.version}:${d.id}`} load={()=>api.kycDocument(id,d.id)} mime={d.mime_type} label={humanize(d.document_type)}>
                  <button
                    type="button"
                    className="btn btn-secondary btn-sm"
                    aria-label={`Open ${humanize(d.document_type)}`}
                    onClick={() => {
                      setDocError(null);
                      openBlob(() => api.kycDocument(id, d.id)).catch(setDocError);
                    }}
                  >
                    Open
                  </button>
                  </EvidencePreview>
                </li>
              ))}
            </ul>
          )}
        </Card>
      </div>

      <Card title="Compliance checks">
        {!k.checks.length ? (
          <Empty>No checks recorded yet.</Empty>
        ) : (
          <div className="table-wrap">
            <table className="table">
              <thead>
                <tr>
                  <th scope="col">Check</th>
                  <th scope="col">Result</th>
                  <th scope="col">Notes</th>
                  <th scope="col">Recorded</th>
                  <th scope="col">Valid until</th>
                </tr>
              </thead>
              <tbody>
                {k.checks.map((c, i) => (
                  <tr key={c.id ?? i}>
                    <td>{humanize(c.check_type)}</td>
                    <td><Status value={c.result} /></td>
                    <td>
                      {c.lookup_reference ? `Manual lookup reference: ${c.lookup_reference}` : c.notes ?? '—'}
                      {c.check_type === 'sanctions' && !c.lookup_reference && (
                        <div className="muted small">Manual lookup reference missing</div>
                      )}
                    </td>
                    <td>{dateTime(c.created_at)}</td>
                    <td>{dateTime(c.expires_at)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
        <form
          className="inline-form"
          onSubmit={(e) => {
            e.preventDefault();
            if (!checkDisabled) addCheck.mutate();
          }}
        >
          <label className="field">
            <span className="label">Check</span>
            <select aria-label="Check" disabled={checkPending} value={checkType} onChange={(e) => setCheckType(e.target.value as CheckType)}>
              <option value="identity">Identity</option>
              <option value="address">Address</option>
              <option value="sanctions">Sanctions</option>
            </select>
          </label>
          <label className="field">
            <span className="label">Result</span>
            <select aria-label="Result" disabled={checkPending} value={result} onChange={(e) => setResult(e.target.value as CheckResult)}>
              <option value="pass">Pass</option>
              <option value="review">Needs review</option>
              <option value="fail">Fail</option>
            </select>
          </label>
          {isSanctions ? (
            <label className="field field-grow">
              <span className="label">Sanctions lookup reference (required)</span>
              <input required value={lookupReference} maxLength={200} disabled={checkPending}
                onChange={(e) => setLookupReference(e.target.value)} />
            </label>
          ) : (
            <label className="field field-grow">
              <span className="label">Notes (required)</span>
              <input required value={notes} maxLength={1000} disabled={checkPending} onChange={(e) => setNotes(e.target.value)} />
            </label>
          )}
          <button type="submit" className="btn btn-secondary" disabled={checkDisabled}>
            {addCheck.isPending ? 'Saving…' : 'Record check'}
          </button>
        </form>
        {addCheck.error && <ErrorNote error={addCheck.error} />}
        <p className="muted small">
          New checks are valid for seven days. Record the outcome and reference from the manual sanctions lookup.
        </p>
      </Card>

      <ApprovalHistory key={`${id}:${k.version}`} requestId={id} version={k.version}/>
      <Card title="Decision">
        <DecisionForm
          draftKey={`kyc:${id}`}
          pending={decide.isPending || addCheck.isPending || q.isFetching}
          error={decide.error ?? undefined}
          rejectNote={renewal ? 'This renewal is closed. The applicant can send a new one. To ask for changes to this one, choose Return for changes instead.' : undefined}
          onSubmit={(action, reason) => decide.mutate({ action, reason })}
        />
      </Card>
    </Page>
  );
}
