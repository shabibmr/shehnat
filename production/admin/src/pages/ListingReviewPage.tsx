import { CounterpartyReviewPanel } from '../components/CounterpartyReviewPanel';
import { TermsOfferPanel } from '../components/TermsOfferPanel';
import { useState } from 'react';
import { captureApiSession } from '../api/client';
import { createReviewCommandLock, type ReviewCommandRunner } from '../lib/reviewCommandLock';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { Link, useNavigate, useParams } from 'react-router';
import { useClearDrafts, useDraft } from '../lib/draft';
import { api, type AssessmentOutcome, type DecisionAction } from '../api/endpoints';
import { ShareholderReviewPanel } from '../components/ShareholderReviewPanel';
import { ListingPlanView } from '../components/ListingPlanView';
import { Card, DecisionForm, Empty, ErrorNote, Loading, Page, Status } from '../components/ui';
import { downloadEvidence } from '../lib/downloadEvidence';
import { dateTime, usd, usdToCents, bytes } from '../lib/format';
import { shareholderApprovalError } from '../lib/reviewPolicy';

const outcomes: { value: AssessmentOutcome; label: string }[] = [
  { value: 'acceptable', label: 'Acceptable' },
  { value: 'review', label: 'Needs more review' },
  { value: 'unacceptable', label: 'Unacceptable' },
];

export function ListingReviewPage() {
  const { id = '' } = useParams();
  const navigate = useNavigate();
  const qc = useQueryClient();
  const clearDrafts = useClearDrafts();
  const key = ['listing-review', id];
  const q = useQuery({ queryKey: key, queryFn: () => api.listingReview(id) });
  const listingId = q.data?.listingId;
  const detail = useQuery({
    queryKey: ['staff-listing', listingId],
    queryFn: () => api.staffListing(listingId!),
    enabled: Boolean(listingId),
  });

  const download = useMutation({mutationFn:(doc:{id:string;mime_type:string})=>downloadEvidence(()=>api.listingEvidence(id,doc.id),doc.mime_type),onError:()=>qc.invalidateQueries({queryKey:key})});
  const [price, setPrice] = useDraft(`listing:${id}:price`);
  const [outcome, setOutcome] = useState<AssessmentOutcome>('acceptable');
  const [notes, setNotes] = useDraft(`listing:${id}:assessment`);
  const priceCents = price.trim() ? usdToCents(price) : null;
  const priceOk = priceCents !== null && priceCents !== '0';
  const [commandPending,setCommandPending] = useState(false);
  const [commandLock] = useState(() => createReviewCommandLock(setCommandPending));
  // A review has one versioned command in flight, including its authoritative
  // cache reconciliation. Separate mutations must not compete from the same view.
  const runCommand: ReviewCommandRunner = command => commandLock.run(async () => {
    const assertSession = captureApiSession();
    try {
      const receipt = await command();
      assertSession();
      return receipt;
    } finally {
      let current = true;
      try { assertSession(); } catch { current = false; }
      if (current) {
        await Promise.all([
          qc.invalidateQueries({queryKey:key}),
          qc.invalidateQueries({queryKey:['shareholder-review',id]}),
          qc.invalidateQueries({queryKey:['staff-listing',listingId]}),
          qc.invalidateQueries({queryKey:['approvals']}),
          qc.invalidateQueries({queryKey:['staff-listings']}),
        ]);
        assertSession();
      }
    }
  });

  const assess = useMutation({
    mutationFn: () => runCommand(() => {
      if (!q.data || q.isFetching || q.error || !priceOk || !notes.trim()) throw new Error('Review the current assessment.');
      return api.listingAssessment(id, {
        version: q.data.version,
        marketPriceCents: priceCents!,
        assessment: notes.trim(),
        outcome,
      });
    }),
    retry: false,
    onSuccess: () => {
      setPrice('');
      setNotes('');
    },
  });

  const shareholder = useQuery({queryKey:['shareholder-review',id],queryFn:()=>api.shareholderReview(id),retry:false});
  const approvalError=shareholderApprovalError(shareholder.data,q.data?.version,shareholder.isPending||shareholder.isFetching||Boolean(shareholder.error)||q.isFetching||Boolean(q.error));
  const decide = useMutation({
    mutationFn: (v: { action: DecisionAction; reason?: string }) => runCommand(() => {
      if (!q.data || q.isFetching || q.error) throw new Error('Review the current version.');
      if(v.action==='approve'&&approvalError)throw new Error(approvalError);
      return api.listingDecision(id, { version: q.data.version, ...v });
    }),
    retry: false,
    onSuccess: (result) => {
      clearDrafts(`listing:${id}`);
      if (!result.walletShortCents) navigate('/approvals');
    },
  });

  if (decide.data?.walletShortCents) return (
    <Page title="Returned to the Deal Broker">
      <p role="status">
        The listing was not approved. The Deal Broker's Wallet is {usd(decide.data.walletShortCents)} short of the Broker contribution,
        so it was returned automatically and no escrow account was opened.
      </p>
      <p><Link to="/approvals">Back to the review queue</Link></p>
    </Page>
  );
  if (q.isPending) return <Page title="Listing review"><Loading /></Page>;
  if (q.error) return <Page title="Listing review"><ErrorNote error={q.error} /></Page>;
  const r = q.data;
  const commandBusy = commandPending || assess.isPending || decide.isPending || q.isFetching || shareholder.isFetching;
  const expectedSale = detail.data?.plan?.expected_sale_cents;

  return (
    <Page title={detail.data?.plan ? `Listing review: ${detail.data.plan.name}` : 'Listing review'}>
      <p className="muted">
        Revision {r.revision}. Approval needs an effective financial rule and an acceptable market assessment, and creates
        the listing's escrow account. When Wallet funding is switched on, it also moves the Broker contribution into it.
      </p>

      {detail.isPending ? (
        <Loading label="Loading the listing" />
      ) : detail.error ? (
        <ErrorNote error={detail.error} />
      ) : (
        <ListingPlanView detail={detail.data} />
      )}

      {detail.isSuccess&&!detail.isFetching&&<CounterpartyReviewPanel detail={detail.data} reviewRevision={r.revision}/>}
      <ShareholderReviewPanel key={id} id={id} reviewVersion={r.version} disabled={commandBusy} runCommand={runCommand} />
      <Card title="Listing evidence">
        <p className="muted">Clean, authorized documents linked to review revision {r.revision}. Downloads are audited.</p>
        {r.documents===undefined ? <Empty>Secure evidence metadata is unavailable.</Empty> : !r.documents.length ? <Empty>No downloadable evidence is linked to this revision.</Empty> : <ul className="list">
          {r.documents.map((doc,index)=><li key={doc.id} className="list-row"><span>Evidence {index+1} · {doc.mime_type} · {bytes(doc.size_bytes)}</span><button type="button" className="btn btn-secondary btn-sm" disabled={q.isFetching||download.isPending||decide.isPending} aria-label={`Download listing evidence ${index+1}`} onClick={()=>download.mutate(doc)}>Download</button></li>)}
        </ul>}
        {download.error&&<ErrorNote error={download.error}/>}
      </Card>

      <Card title="Market assessment">
        <p className="muted small">
          Check the expected sale price against the market. Expected sale: {usd(expectedSale)}.
        </p>
        {!r.assessments.length ? (
          <Empty>No market assessment recorded yet. Approval will be refused until one is acceptable.</Empty>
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
        <form
          className="inline-form"
          onSubmit={(e) => {
            e.preventDefault();
            if (!commandBusy && priceOk && notes.trim()) assess.mutate();
          }}
        >
          <label className="field">
            <span className="label">Market price in USD</span>
            <input
              inputMode="decimal"
              disabled={commandBusy}
              value={price}
              onChange={(e) => setPrice(e.target.value)}
              placeholder="48,000.00"
              aria-invalid={Boolean(price.trim()) && !priceOk}
              aria-describedby="market-price-hint"
            />
            {price.trim() && (
              <span id="market-price-hint" className={priceOk ? 'muted small' : 'error-text small'}>
                {priceOk ? usd(priceCents) : 'Enter an amount above zero with at most 2 decimals.'}
              </span>
            )}
          </label>
          <label className="field">
            <span className="label">Outcome</span>
            <select aria-label="Outcome" disabled={commandBusy} value={outcome} onChange={(e) => setOutcome(e.target.value as AssessmentOutcome)}>
              {outcomes.map((o) => (
                <option key={o.value} value={o.value}>
                  {o.label}
                </option>
              ))}
            </select>
          </label>
          <label className="field field-grow">
            <span className="label">Assessment (required)</span>
            <input disabled={commandBusy} value={notes} maxLength={2000} onChange={(e) => setNotes(e.target.value)} placeholder="Sources and reasoning" />
          </label>
          <button type="submit" className="btn btn-secondary" disabled={!priceOk || !notes.trim() || commandBusy}>
            {assess.isPending ? 'Saving…' : 'Record assessment'}
          </button>
        </form>
        {assess.error && <ErrorNote error={assess.error} />}
      </Card>

      <TermsOfferPanel key={`${id}:${r.version}`} id={id} version={r.version} disabled={commandBusy} runCommand={runCommand} onOffered={async()=>{clearDrafts(`listing:${id}`);navigate('/approvals');}} />
      <Card title="Decision">
        <DecisionForm
          draftKey={`listing:${id}`}
          approvalError={approvalError}
          extra={shareholder.data?.waiverRequested?<p role="note">Approval locks the waiver and immediately transfers {usd(shareholder.data.standInCents)} from treasury to escrow. The server rejects the entire approval if any check fails.</p>:undefined}
          pending={commandBusy}
          error={decide.error ?? undefined}
          onSubmit={(action, reason) => {if(!commandBusy)decide.mutate({ action, reason });}}
        />
      </Card>
    </Page>
  );
}
