import {snapshotText,snapshotNumber} from '../lib/snapshot';
import { useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { useNavigate, useParams } from 'react-router';
import { api, type DealBrokerRegistration, type DecisionAction } from '../api/endpoints';
import { useCountryName } from '../api/reference';
import { Card, DecisionForm, Details, Empty, ErrorNote, Loading, Page } from '../components/ui';
import { useClearDrafts, useDraft } from '../lib/draft';
import { humanize, usd, usdToCents } from '../lib/format';
import { exposureDecision } from '../lib/reviewPolicy';
import { tradingEvidenceKey } from '../lib/tradingEvidence';
import { captureApiSession } from '../api/client';
import { openBlob } from '../lib/openBlob';
import { EvidencePreview } from '../components/EvidencePreview';
import { ApprovalHistory } from '../components/ApprovalHistory';

const shown = new Set([
  'version',
  'tradingName',
  'registrationCountryId',
  'registrationNumber',
  'activities',
  'yearsOfExperience',
  'previousShipmentCount',
  'documentVersionId',
  'acknowledged',
]);

function extraFields(p: DealBrokerRegistration['profile']): Record<string, unknown> {
  return Object.fromEntries(Object.entries(p).filter(([k]) => !shown.has(k)));
}

// Deal Broker registration review ("manager application" in the API).
export function ManagerReviewPage() {
  const { id = '' } = useParams();
  const navigate = useNavigate();
  const qc = useQueryClient();
  const clearDrafts = useClearDrafts();
  const countryName = useCountryName();
  const q = useQuery({ queryKey: ['manager-application', id], queryFn: () => api.managerApplication(id) });

  const [limit, setLimit] = useDraft(`dealbroker:${id}:limit`);
  const [override, setOverride] = useState(false);
  const [attestation, setAttestation] = useState<{key: string; assertSession: () => void} | null>(null);
  const evidenceKey = tradingEvidenceKey(id, q.data);
  let tradingVerified = false;
  if (attestation && evidenceKey !== null && attestation.key === evidenceKey) {
    try { attestation.assertSession(); tradingVerified = true; } catch { /* stale session */ }
  }
  const [docError, setDocError] = useState<unknown>(null);
  const limitCents = limit.trim() ? usdToCents(limit) : undefined;

  const canOverride = q.data?.canOverrideExposureLimit === true;
  const useOverride = canOverride && override;
  const defaultCents = q.data?.defaultExposureLimitCents;
  const validation = exposureDecision(defaultCents, canOverride, useOverride, limit, tradingVerified, 'validation-placeholder');
  const approvalError = validation.error;

  const decide = useMutation({
    mutationFn: async (v: { action: DecisionAction; reason?: string }) => {
      const assertSession = captureApiSession();
      const displayed = q.data!;
      if (v.action === 'approve') {
        if (!tradingVerified || !attestation) throw new Error('Verify the current trading evidence before approving.');
        const fresh = await api.managerApplication(id);
        assertSession();
        attestation.assertSession();
        if (tradingEvidenceKey(id, fresh) !== attestation.key ||
            fresh.defaultExposureLimitCents !== displayed.defaultExposureLimitCents ||
            fresh.exposureSettingVersion !== displayed.exposureSettingVersion ||
            fresh.canOverrideExposureLimit !== displayed.canOverrideExposureLimit) {
          setAttestation(null);
          await qc.invalidateQueries({ queryKey: ['manager-application', id] });
          throw new Error('Registration or exposure settings changed. Review the current details and evidence again.');
        }
      }
      const checked = exposureDecision(defaultCents, canOverride, useOverride, limit, tradingVerified, v.reason ?? '');
      if (v.action === 'approve' && checked.error) throw new Error(checked.error);
      assertSession();
      return api.managerDecision(id, {
        version: displayed.version,
        ...v,
        ...(v.action === 'approve' && checked.exposureLimitCents ? { exposureLimitCents: checked.exposureLimitCents } : {}),
        ...(v.action === 'approve' ? { tradingVerified } : {}),
      });
    },
    onSuccess: async () => {
      await qc.invalidateQueries({ queryKey: ['approvals'] });
      clearDrafts(`dealbroker:${id}`);
      navigate('/approvals');
    },
  });

  if (q.isPending) return <Page title="Deal Broker registration"><Loading /></Page>;
  if (q.error) return <Page title="Deal Broker registration"><ErrorNote error={q.error} /></Page>;
  const { profile, documents } = q.data;
  const extra = extraFields(profile);

  return (
    <Page title={`Deal Broker registration: ${snapshotText(profile.tradingName) ?? 'Unnamed'}`}>
      <p className="muted">Every view and document download is recorded in the audit log.</p>
      <div className="grid-2">
        <Card title="Submitted details">
          <dl className="details">
            {[
              ['Trading name', snapshotText(profile.tradingName) ?? '—'],
              ['Registration country', countryName(snapshotText(profile.registrationCountryId))],
              ['Registration number', snapshotText(profile.registrationNumber) || 'Not given (individual trader)'],
              ['Trading activities', snapshotText(profile.activities) ?? '—'],
              ['Years of experience', snapshotNumber(profile.yearsOfExperience) ?? '—'],
              ['Previous shipments', snapshotNumber(profile.previousShipmentCount) ?? '—'],
              ['Declaration accepted', profile.acknowledged === true ? 'Yes' : 'No'],
            ].map(([label, value]) => (
              <div key={String(label)} className="details-row">
                <dt>{label}</dt>
                <dd>{String(value)}</dd>
              </div>
            ))}
          </dl>
          {Object.keys(extra).length > 0 && (
            <>
              <p className="label">Other submitted fields</p>
              <Details data={extra} />
            </>
          )}
        </Card>
        <Card title="Trading evidence">
          <p className="muted">Manual review of the current submitted evidence is required. Uploads alone do not verify trading eligibility.</p>
          {evidenceKey === null && <p role="status">The current trading profile evidence is unavailable or does not match this registration. Approval is unavailable; return or reject remains possible.</p>}
          {docError !== null && <ErrorNote error={docError} />}
          {!documents.length ? (
            <Empty>No clean documents are linked to this registration.</Empty>
          ) : (
            <ul className="list">
              {documents.map((d) => (
                <li key={d.id} className="list-row review-evidence-row">
                  <span className="review-evidence-label">
                    {humanize(d.document_type)}
                    <span className="muted"> · {d.mime_type}</span>
                  </span>
                  <EvidencePreview key={`${id}:${q.data.version}:${d.id}`} load={()=>api.managerDocument(id,d.id)} mime={d.mime_type} label={humanize(d.document_type)}>
                  <button
                    type="button"
                    className="btn btn-secondary btn-sm"
                    aria-label={`Download ${humanize(d.document_type)}`}
                    onClick={() => {
                      setDocError(null);
                      openBlob(() => api.managerDocument(id, d.id)).catch(setDocError);
                    }}
                  >
                    Download
                  </button>
                  </EvidencePreview>
                </li>
              ))}
            </ul>
          )}
        </Card>
      </div>
      <ApprovalHistory key={`${id}:${q.data.version}`} requestId={id} version={q.data.version}/>
      <Card title="Decision">
        <DecisionForm
          draftKey={`dealbroker:${id}`}
          pending={decide.isPending || q.isFetching}
          approvalError={approvalError}
          approvalReasonRequired={useOverride}
          error={decide.error ?? undefined}
          onSubmit={(action, reason) => decide.mutate({ action, reason })}
          extra={
            <div className="grid-2">
              <div className="field">
                <span className="label">Platform default exposure (USD)</span>
                <strong>{usd(defaultCents)}</strong>
                <span className="muted small">Setting version: {q.data.exposureSettingVersion ?? 'Unavailable'}</span>
                {canOverride ? <label className="checkbox">
                  <input type="checkbox" checked={useOverride} disabled={decide.isPending} onChange={e => {setOverride(e.target.checked);setLimit('');}} />
                  Override platform default
                </label> : <span className="muted small">Only the owner can override this limit.</span>}
                {useOverride && <label className="field">
                  <span className="label">Custom exposure limit (USD)</span>
                  <input inputMode="decimal" value={limit} disabled={decide.isPending} onChange={e=>setLimit(e.target.value)} aria-invalid={Boolean(limit.trim()) && !limitCents} aria-describedby="exposure-limit-hint" />
                  <span id="exposure-limit-hint" className="muted small">{limitCents ? usd(limitCents) : 'Enter a positive amount with at most two decimals.'} A reason is required below.</span>
                </label>}
              </div>
              <label className="checkbox">
                <input type="checkbox" checked={tradingVerified} disabled={evidenceKey === null || q.isFetching || decide.isPending} onChange={(e) => setAttestation(e.target.checked && evidenceKey !== null ? {key: evidenceKey, assertSession: captureApiSession()} : null)} />
                Trading evidence verified
              </label>
            </div>
          }
        />
      </Card>
    </Page>
  );
}
