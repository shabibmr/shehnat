import { useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { useNavigate, useParams } from 'react-router';
import { api, type DecisionAction } from '../api/endpoints';
import { Card, DecisionForm, Details, ErrorNote, Loading, Page } from '../components/ui';
import { bytes, humanize, usd, usdToCents } from '../lib/format';
import { openBlob } from '../lib/openBlob';

interface DocRow {
  id: string;
  document_type?: string;
  mime_type?: string;
  size_bytes?: number | string;
}

// Deal Broker registration review ("manager" in the API). The detail response
// is not typed yet, so the submitted data is shown generically. Documents are
// picked out if the response has them.
export function ManagerReviewPage() {
  const { id = '' } = useParams();
  const navigate = useNavigate();
  const qc = useQueryClient();
  const q = useQuery({ queryKey: ['manager-application', id], queryFn: () => api.managerApplication(id) });

  const [limit, setLimit] = useState('');
  const [tradingVerified, setTradingVerified] = useState(false);
  const [docError, setDocError] = useState<unknown>(null);
  const limitCents = limit.trim() ? usdToCents(limit) : undefined;

  const decide = useMutation({
    mutationFn: (v: { action: DecisionAction; reason?: string }) =>
      api.managerDecision(id, {
        version: Number(q.data!.version),
        ...v,
        ...(v.action === 'approve' && limitCents ? { exposureLimitCents: limitCents } : {}),
        ...(v.action === 'approve' ? { tradingVerified } : {}),
      }),
    onSuccess: async () => {
      await qc.invalidateQueries({ queryKey: ['approvals'] });
      navigate('/approvals');
    },
  });

  if (q.isPending) return <Page title="Deal Broker registration"><Loading /></Page>;
  if (q.error) return <Page title="Deal Broker registration"><ErrorNote error={q.error} /></Page>;

  const { documents, ...rest } = q.data;
  const docs = Array.isArray(documents) ? (documents as DocRow[]) : [];

  return (
    <Page title="Deal Broker registration">
      <div className="grid-2">
        <Card title="Application">
          <Details data={rest} />
        </Card>
        <Card title="Documents">
          {docError !== null && <ErrorNote error={docError} />}
          {!docs.length ? (
            <p className="empty">No documents in this response.</p>
          ) : (
            <ul className="list">
              {docs.map((d) => (
                <li key={d.id} className="list-row">
                  <span>
                    {humanize(d.document_type)}
                    <span className="muted"> · {d.mime_type ?? 'file'} · {bytes(d.size_bytes)}</span>
                  </span>
                  <button
                    type="button"
                    className="btn btn-secondary btn-sm"
                    onClick={() => {
                      setDocError(null);
                      openBlob(() => api.managerDocument(id, d.id)).catch(setDocError);
                    }}
                  >
                    Open
                  </button>
                </li>
              ))}
            </ul>
          )}
        </Card>
      </div>
      <Card title="Decision">
        <DecisionForm
          pending={decide.isPending}
          error={decide.error ?? undefined}
          onSubmit={(action, reason) => decide.mutate({ action, reason })}
          extra={
            <div className="grid-2">
              <label className="field">
                <span className="label">Exposure limit in USD (on approval)</span>
                <input inputMode="decimal" value={limit} onChange={(e) => setLimit(e.target.value)} placeholder="250,000.00" />
                {limit.trim() && (
                  <span className={limitCents ? 'muted small' : 'error-text small'}>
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
