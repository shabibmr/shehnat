import { useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { useNavigate, useParams } from 'react-router';
import { api, type DealBrokerRegistration, type DecisionAction } from '../api/endpoints';
import { useCountryName } from '../api/reference';
import { Card, DecisionForm, Details, Empty, ErrorNote, Loading, Page } from '../components/ui';
import { useClearDrafts, useDraft } from '../lib/draft';
import { humanize, usd, usdToCents } from '../lib/format';
import { openBlob } from '../lib/openBlob';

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
  const [tradingVerified, setTradingVerified] = useState(false);
  const [docError, setDocError] = useState<unknown>(null);
  const limitCents = limit.trim() ? usdToCents(limit) : undefined;

  const decide = useMutation({
    mutationFn: (v: { action: DecisionAction; reason?: string }) =>
      api.managerDecision(id, {
        version: q.data!.version,
        ...v,
        ...(v.action === 'approve' && limitCents ? { exposureLimitCents: limitCents } : {}),
        ...(v.action === 'approve' ? { tradingVerified } : {}),
      }),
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
    <Page title={`Deal Broker registration: ${profile.tradingName ?? 'Unnamed'}`}>
      <p className="muted">Every view and document download is recorded in the audit log.</p>
      <div className="grid-2">
        <Card title="Submitted details">
          <dl className="details">
            {[
              ['Trading name', profile.tradingName ?? '—'],
              ['Registration country', countryName(profile.registrationCountryId)],
              ['Registration number', profile.registrationNumber || 'Not given (individual trader)'],
              ['Trading activities', profile.activities ?? '—'],
              ['Years of experience', profile.yearsOfExperience ?? '—'],
              ['Previous shipments', profile.previousShipmentCount ?? '—'],
              ['Declaration accepted', profile.acknowledged ? 'Yes' : 'No'],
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
          {docError !== null && <ErrorNote error={docError} />}
          {!documents.length ? (
            <Empty>No clean documents are linked to this registration.</Empty>
          ) : (
            <ul className="list">
              {documents.map((d) => (
                <li key={d.id} className="list-row">
                  <span>
                    {humanize(d.document_type)}
                    <span className="muted"> · {d.mime_type}</span>
                  </span>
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
                </li>
              ))}
            </ul>
          )}
        </Card>
      </div>
      <Card title="Decision">
        <DecisionForm
          draftKey={`dealbroker:${id}`}
          pending={decide.isPending}
          error={decide.error ?? undefined}
          onSubmit={(action, reason) => decide.mutate({ action, reason })}
          extra={
            <div className="grid-2">
              <label className="field">
                <span className="label">Exposure limit in USD (on approval)</span>
                <input
                  inputMode="decimal"
                  value={limit}
                  onChange={(e) => setLimit(e.target.value)}
                  placeholder="250,000.00"
                  aria-invalid={Boolean(limit.trim()) && !limitCents}
                  aria-describedby="exposure-limit-hint"
                />
                {limit.trim() && (
                  <span id="exposure-limit-hint" className={limitCents ? 'muted small' : 'error-text small'}>
                    {limitCents ? usd(limitCents) : 'Enter an amount with at most 2 decimals.'}
                  </span>
                )}
              </label>
              <label className="checkbox">
                <input type="checkbox" checked={tradingVerified} onChange={(e) => setTradingVerified(e.target.checked)} />
                Trading evidence verified
              </label>
            </div>
          }
        />
      </Card>
    </Page>
  );
}
