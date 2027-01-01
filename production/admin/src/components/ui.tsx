import { useEffect, useRef, useState, type ReactNode } from 'react';
import { errorMessage, supportReport } from '../api/client';
import type { DecisionAction } from '../api/endpoints';
import { useDraft } from '../lib/draft';
import { humanize } from '../lib/format';

// Moves focus to the page heading when a page opens, so keyboard and screen
// reader users land on the new content after navigating.
export function Page({ title, actions, children }: { title: string; actions?: ReactNode; children: ReactNode }) {
  const heading = useRef<HTMLHeadingElement>(null);
  useEffect(() => {
    heading.current?.focus({ preventScroll: true });
  }, []);
  return (
    <section className="page">
      <header className="page-header">
        <h1 className="page-title" ref={heading} tabIndex={-1}>
          {title}
        </h1>
        {actions && <div className="page-actions">{actions}</div>}
      </header>
      {children}
    </section>
  );
}

export function Card({ title, children }: { title?: string; children: ReactNode }) {
  return (
    <section className="card">
      {title && <h2 className="section-title">{title}</h2>}
      {children}
    </section>
  );
}

export function Loading({ label = 'Loading' }: { label?: string }) {
  return (
    <p className="muted" role="status">
      {label}…
    </p>
  );
}

export function ErrorNote({ error }: { error: unknown }) {
  const [showReport, setShowReport] = useState(false);
  return (
    <div className="status status-danger">
      <span role="alert">
        <span className="status-word">Error</span> {errorMessage(error)}
      </span>{' '}
      <button type="button" className="btn btn-secondary btn-sm" aria-expanded={showReport} onClick={() => setShowReport(v => !v)}>
        {showReport ? 'Hide support reference' : 'Show support reference'}
      </button>
      {showReport && (
        <label className="field">
          <span className="label">Copy this reference when contacting support</span>
          <input readOnly value={supportReport(error)} onFocus={e => e.currentTarget.select()} />
        </label>
      )}
    </div>
  );
}

const tone: Record<string, 'success' | 'warning' | 'danger' | 'neutral'> = {
  approved: 'success',
  pass: 'success',
  active: 'success',
  pending: 'warning',
  in_review: 'warning',
  review: 'warning',
  returned: 'warning',
  rejected: 'danger',
  fail: 'danger',
};

// Status never relies on colour alone: it always shows the word.
export function Status({ value }: { value: string | null | undefined }) {
  const t = (value && tone[value]) || 'neutral';
  return <span className={`badge badge-${t}`}>{humanize(value)}</span>;
}

export function Empty({ children }: { children: ReactNode }) {
  return <p className="empty">{children}</p>;
}

// Renders an object whose shape the API has not pinned down yet.
export function Details({ data }: { data: Record<string, unknown> }) {
  const entries = Object.entries(data);
  if (!entries.length) return <Empty>No details.</Empty>;
  return (
    <dl className="details">
      {entries.map(([k, v]) => (
        <div key={k} className="details-row">
          <dt>{humanize(k)}</dt>
          <dd>
            {v === null || v === undefined || v === '' ? (
              '—'
            ) : typeof v === 'object' ? (
              <pre className="json">{JSON.stringify(v, null, 2)}</pre>
            ) : (
              String(v)
            )}
          </dd>
        </div>
      ))}
    </dl>
  );
}

const actionLabels: Record<DecisionAction, string> = {
  approve: 'Approve',
  return: 'Return for changes',
  reject: 'Reject',
};

// Approve / return / reject with a reason and a second, explicit confirmation.
// Return and reject require a reason so the applicant knows what to fix.
export function DecisionForm({
  onSubmit,
  pending,
  error,
  extra,
  draftKey,
  approvalError,
  approvalReasonRequired = false,
  rejectNote = 'Rejecting cannot be undone by the applicant. To ask for changes, choose Return for changes instead.',
}: {
  onSubmit: (action: DecisionAction, reason: string | undefined) => void;
  pending: boolean;
  error?: unknown;
  extra?: ReactNode;
  /** sessionStorage key for the typed reason; cleared by the page on success. */
  draftKey: string;
  approvalError?: string;
  approvalReasonRequired?: boolean;
  rejectNote?: string;
}) {
  const [action, setAction] = useState<DecisionAction | null>(null);
  const [reason, setReason] = useDraft(`${draftKey}:reason`);
  const needsReason = action === 'reject' || action === 'return' || (action === 'approve' && approvalReasonRequired);
  const reasonOk = reason.trim().length <= 1000 && (!needsReason || reason.trim().length > 0);

  return (
    <div className="decision">
      <fieldset className="field">
        <legend className="label">Decision</legend>
        <div className="segmented">
          {(Object.keys(actionLabels) as DecisionAction[]).map((a) => (
            <label key={a} className={`segment ${action === a ? 'is-selected' : ''}`}>
              <input
                type="radio"
                name="decision"
                value={a}
                checked={action === a}
                onChange={() => setAction(a)}
              />
              {actionLabels[a]}
            </label>
          ))}
        </div>
      </fieldset>
      {action === 'return' && <p className="muted">The applicant can correct the submission and submit a new revision.</p>}
      {action === 'reject' && (
        <div className="status status-warning">
          <span className="status-word">Final</span> {rejectNote}
        </div>
      )}
      {extra}
      <label className="field">
        <span className="label">Reason {needsReason ? '(required)' : '(optional)'}</span>
        <textarea
          value={reason}
          maxLength={1000}
          rows={3}
          onChange={(e) => setReason(e.target.value)}
        />
      </label>
      {action === 'approve' && approvalError && <p role="alert" className="error-text">{approvalError}</p>}
      {error !== undefined && error !== null && <ErrorNote error={error} />}
      <button
        type="button"
        className={`btn ${action === 'reject' ? 'btn-danger' : 'btn-primary'}`}
        disabled={!action || !reasonOk || pending || (action === 'approve' && Boolean(approvalError))}
        onClick={() => action && onSubmit(action, reason.trim() || undefined)}
      >
        {pending ? 'Saving…' : action ? `Confirm: ${actionLabels[action].toLowerCase()}` : 'Choose a decision'}
      </button>
    </div>
  );
}
