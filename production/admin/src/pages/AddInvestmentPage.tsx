import { useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { Link, useSearchParams } from 'react-router';
import { codeMessage } from '../api/client';
import { investorDirectory } from '../api/investors';
import { decideInvestment, investmentConsent, investmentDetail, investmentList, investmentOptions, recordInvestment, uploadConsent, type InvestmentDetail, type InvestmentOptions, type InvestmentStatus } from '../api/staffInvestments';
import { useMe } from '../auth/auth';
import { EvidencePreview } from '../components/EvidencePreview';
import { Rows, Table } from '../components/InvestorMoney';
import { Card, Empty, ErrorNote, Loading, Page, Status } from '../components/ui';
import { dateTime, usd, usdToCents } from '../lib/format';
import { base64, isProofType, validProof } from '../lib/proofFile';
import { ExportButtons } from '../components/ExportButtons';
import { staffInvestmentsReport } from '../lib/reports';

type Deal = InvestmentOptions['deals'][number];

/** Why this amount cannot go into this deal from this Wallet, or null. The server checks again. */
export function amountProblem(cents: string | null, deal: Pick<Deal, 'remainingCents' | 'minimumCents'>, walletCents: string): string | null {
  if (!cents || BigInt(cents) <= 0n) return 'Enter an amount in USD.';
  const amount = BigInt(cents), room = BigInt(deal.remainingCents);
  if (amount > room) return `Only ${usd(deal.remainingCents)} is left in this deal.`;
  if (amount < BigInt(deal.minimumCents) && amount !== room) return `The minimum is ${usd(deal.minimumCents)}, or exactly what is left.`;
  if (amount > BigInt(walletCents)) return 'The Wallet does not hold this amount.';
  return null;
}

export function AddInvestmentPage() {
  const me = useMe();
  const allowed = me.permissions.includes('treasury.manage');
  const [params, setParams] = useSearchParams();
  const investor = params.get('investor'), listing = params.get('listing');
  const options = useQuery({ queryKey: ['investment-options', me.id, investor], queryFn: () => investmentOptions(investor), enabled: allowed, retry: false });
  const pick = (key: 'investor' | 'listing', value: string | null) => {
    const next = new URLSearchParams(params);
    if (value) next.set(key, value);
    else next.delete(key);
    setParams(next);
  };
  if (!allowed) return <Page title="Add investment"><Empty>You do not have permission to add investments.</Empty></Page>;
  return (
    <Page title="Add investment">
      <p className="muted">Invest from an investor’s Wallet with their signed consent. Money moves only after a different staff member approves the entry.</p>
      {options.isPending ? <Loading /> : options.error ? <><ErrorNote error={options.error} />{investor && <button type="button" className="btn btn-secondary" onClick={() => pick('investor', null)}>Choose another investor</button>}</> : !options.data.enabled ? (
        <div className="status status-warning" role="status"><span className="status-word">Switched off</span> Recording and approving investments is not enabled.</div>
      ) : (
        <Card title="Record an investment">
          {options.data.investor ? (
            <RecordForm key={options.data.investor.partyId} investor={options.data.investor} options={options.data} listing={listing} onListing={(v) => pick('listing', v)} onChangeInvestor={() => pick('investor', null)} />
          ) : <FindInvestor onPick={(id) => pick('investor', id)} />}
        </Card>
      )}
      <Entries />
    </Page>
  );
}

function FindInvestor({ onPick }: { onPick: (id: string) => void }) {
  const me = useMe();
  const [search, setSearch] = useState('');
  const [submitted, setSubmitted] = useState('');
  const filters = new URLSearchParams({ search: submitted, status: 'active', kyc: 'approved' }).toString();
  const q = useQuery({ queryKey: ['investors', me.id, filters, null], queryFn: () => investorDirectory(filters, null), enabled: submitted.length >= 2, retry: false });
  return (
    <>
      <form className="card-form" onSubmit={(e) => { e.preventDefault(); setSubmitted(search.trim()); }}>
        <label className="field"><span className="label">Find the investor by number, name or email</span><input type="search" value={search} maxLength={200} onChange={(e) => setSearch(e.target.value)} /></label>
        <button type="submit" className="btn btn-primary" disabled={search.trim().length < 2}>Search</button>
      </form>
      {submitted && (q.isPending ? <Loading /> : q.error ? <ErrorNote error={q.error} /> : (
        <Table
          head={['Investor', 'Number', 'Email', 'Choose']}
          empty="No active investor with approved KYC matches."
          rows={q.data.items.map((p) => ({ key: p.partyId, cells: [<bdi>{p.displayName}</bdi>, <bdi className="mono">{p.partyNumber}</bdi>, <bdi>{p.email}</bdi>, <button type="button" className="btn btn-secondary btn-sm" aria-label={`Choose ${p.displayName}`} onClick={() => onPick(p.partyId)}>Choose</button>] }))}
        />
      ))}
    </>
  );
}

function RecordForm({ investor, options, listing, onListing, onChangeInvestor }: {
  investor: NonNullable<InvestmentOptions['investor']>; options: InvestmentOptions; listing: string | null; onListing: (id: string | null) => void; onChangeInvestor: () => void;
}) {
  const me = useMe();
  const qc = useQueryClient();
  const [amount, setAmount] = useState('');
  const [signedOn, setSignedOn] = useState('');
  const [file, setFile] = useState<File | null>(null);
  // A retry of the same entry reuses its consent file and key, so it is recorded once.
  const [attempt, setAttempt] = useState<{ key: string; consent: string | null }>(() => ({ key: crypto.randomUUID(), consent: null }));
  const [done, setDone] = useState(false);
  const deals = options.deals.filter((d) => !d.ownDeal);
  const deal = deals.find((d) => d.listingId === listing) ?? null;
  const cents = usdToCents(amount);
  const problem = deal ? amountProblem(cents, deal, investor.walletBalanceCents) : null;
  const save = useMutation({
    mutationFn: async () => {
      if (!deal || !cents || !file || !isProofType(file.type)) throw new Error('Complete the form.');
      let consent = attempt.consent;
      if (!consent) {
        consent = (await uploadConsent({ partyId: investor.partyId, filename: file.name, mimeType: file.type, base64: await base64(file) })).documentVersionId;
        setAttempt((a) => ({ ...a, consent }));
      }
      return recordInvestment({ partyId: investor.partyId, listingId: deal.listingId, listingVersionId: deal.listingVersionId, amountCents: cents, consentSignedOn: signedOn, consentDocumentVersionId: consent }, attempt.key);
    },
    onSuccess: async () => {
      setAmount(''); setSignedOn(''); setFile(null); setAttempt({ key: crypto.randomUUID(), consent: null }); setDone(true);
      await qc.invalidateQueries({ queryKey: ['staff-investments', me.id] });
    },
  });
  const changed = (keepConsent = true) => { setDone(false); setAttempt((a) => ({ key: crypto.randomUUID(), consent: keepConsent ? a.consent : null })); save.reset(); };
  const ready = !!deal && !problem && !!signedOn && validProof(file);
  return (
    <form className="card-form" onSubmit={(e) => { e.preventDefault(); if (ready && !save.isPending) save.mutate(); }}>
      <p>
        <strong><bdi>{investor.displayName}</bdi></strong> (legal name <bdi>{investor.legalName}</bdi>, <bdi className="mono">{investor.partyNumber}</bdi>) · Wallet {usd(investor.walletBalanceCents)}{' '}
        <button type="button" className="btn btn-secondary btn-sm" disabled={save.isPending} onClick={onChangeInvestor}>Change investor</button>
      </p>
      {investor.blockedReason ? <p role="alert" className="error-text">{codeMessage(investor.blockedReason)}</p> : deals.length === 0 ? <Empty>No deal is open for this investor now.</Empty> : (
        <>
          <label className="field"><span className="label">Deal</span>
            <select value={deal?.listingId ?? ''} disabled={save.isPending} onChange={(e) => { onListing(e.target.value || null); changed(); }}>
              <option value="">Select</option>
              {deals.map((d) => <option key={d.listingId} value={d.listingId}>{d.number} · {d.name} · {usd(d.remainingCents)} left</option>)}
            </select>
          </label>
          {listing && !deal && <p role="alert" className="error-text">That deal is not open for this investor. Choose another.</p>}
          {deal && (
            <>
              <Rows
                rows={[
                  ['Deal Broker', <bdi>{deal.brokerName}</bdi>], ['Deal amount', usd(deal.targetCents)], ['Still open', usd(deal.remainingCents)], ['Minimum', usd(deal.minimumCents)],
                  ['Share of profit to all capital', `${Number(deal.investorProfitPct)}%`], ['Expected length', `${deal.cycleDays} days`], ['Rules', `${deal.ruleCode} · revision ${deal.ruleRevision}`],
                ]}
              />
              <label className="field"><span className="label">Amount (USD)</span><input inputMode="decimal" maxLength={20} value={amount} disabled={save.isPending} onChange={(e) => { setAmount(e.target.value); changed(); }} /></label>
              {amount && problem && <p role="alert" className="error-text">{problem}</p>}
              <p className="muted">The signed consent must name the investor, this deal and the exact amount, and say that the investor accepts these terms and the risk of loss.</p>
              <label className="field"><span className="label">Date signed</span><input type="date" value={signedOn} disabled={save.isPending} onChange={(e) => { setSignedOn(e.target.value); changed(); }} /></label>
              <label className="field"><span className="label">Signed consent (PDF, JPEG or PNG, up to 5 MiB)</span><input key={String(done)} type="file" accept=".pdf,.jpg,.jpeg,.png" disabled={save.isPending} onChange={(e) => { setFile(e.target.files?.[0] ?? null); changed(false); }} /></label>
              {file && !validProof(file) && <p role="alert" className="error-text">Choose a PDF, JPEG or PNG file up to 5 MiB.</p>}
              <button type="submit" className="btn btn-primary" disabled={!ready || save.isPending}>{save.isPending ? 'Saving…' : 'Record for approval'}</button>
            </>
          )}
        </>
      )}
      {save.error && <ErrorNote error={save.error} />}
      {done && <p role="status">Recorded. No money has moved. A different staff member must approve it.</p>}
    </form>
  );
}

function Entries() {
  const me = useMe();
  const [status, setStatus] = useState<InvestmentStatus>('pending');
  const [cursors, setCursors] = useState<(string | null)[]>([null]);
  const [selected, setSelected] = useState<string | null>(null);
  const after = cursors.at(-1) ?? null;
  const q = useQuery({ queryKey: ['staff-investments', me.id, status, after], queryFn: () => investmentList(status, after), retry: false });
  const turn = (next: (string | null)[]) => { setSelected(null); setCursors(next); };
  return (
    <>
      <Card title="Entries">
        <label className="field"><span className="label">Status</span>
          <select value={status} onChange={(e) => { setStatus(e.target.value as InvestmentStatus); turn([null]); }}>
            <option value="pending">Waiting for approval</option><option value="approved">Approved</option><option value="rejected">Rejected</option>
          </select>
        </label>
        <ExportButtons report="staff-investments" name="Investments added by staff" build={() => staffInvestmentsReport(status)} />
        {q.isPending ? <Loading /> : q.error ? <ErrorNote error={q.error} /> : (
          <>
            <Table
              head={['Investor', 'Deal', 'Amount', 'Recorded', 'Recorded by', 'Actions']}
              empty="No entries with this status."
              rows={q.data.items.map((x) => ({
                key: x.id,
                cells: [<><bdi>{x.partyName}</bdi> <span className="muted">{x.partyNumber}</span></>, <bdi>{x.listingNumber} · {x.dealName}</bdi>, usd(x.amountCents), dateTime(x.recordedAt), x.recordedByYou ? 'You' : 'Another staff member',
                  <button type="button" className="btn btn-secondary btn-sm" aria-label={`Open ${usd(x.amountCents)} for ${x.partyName}`} onClick={() => setSelected(x.id)}>Open</button>],
              }))}
            />
            {(cursors.length > 1 || q.data.nextCursor) && <>
              <button type="button" className="btn btn-secondary" disabled={cursors.length === 1} onClick={() => turn(cursors.slice(0, -1))}>Previous page</button>{' '}
              <button type="button" className="btn btn-secondary" disabled={!q.data.nextCursor} onClick={() => turn([...cursors, q.data.nextCursor])}>Next page</button>
            </>}
          </>
        )}
      </Card>
      {selected && <Review key={selected} id={selected} onClose={() => setSelected(null)} />}
    </>
  );
}

export function InvestmentFacts({ entry: x }: { entry: InvestmentDetail }) {
  const note = x.status !== 'pending' ? null
    : x.recordedByYou ? 'You recorded this entry. A different staff member must approve or reject it.'
    : !x.enabled ? 'Recording and approving investments is switched off.'
    : x.blockedReason ? `It cannot be approved now: ${codeMessage(x.blockedReason)}` : null;
  return (
    <>
      <Rows
        rows={[
          ['Investor', <Link to={`/investors/${x.partyId}/investments`}><bdi>{x.partyName} ({x.partyNumber})</bdi></Link>], ['Legal name', <bdi>{x.partyLegalName}</bdi>], ['Deal', <bdi>{x.listingNumber} · {x.dealName}</bdi>],
          ['Amount', usd(x.amountCents)], ['Wallet now', usd(x.walletBalanceCents)], ['Consent signed', x.consentSignedOn], ['Recorded', dateTime(x.recordedAt)], ['Recorded by', <bdi>{x.recordedByName}</bdi>],
          ['Status', <Status value={x.status} />],
          ...(x.status === 'pending' ? [] : [['Decided', dateTime(x.decidedAt)], ['Decided by', x.decidedByName], ['Reason', x.decisionReason]] as [string, string | null][]),
          ...(x.transactionId ? [['Ledger transaction', <bdi className="mono">{x.transactionId}</bdi>] as [string, React.ReactNode]] : []),
        ]}
      />
      {note && <p className="muted" role="status">{note}</p>}
    </>
  );
}

function Review({ id, onClose }: { id: string; onClose: () => void }) {
  const me = useMe();
  const qc = useQueryClient();
  const q = useQuery({ queryKey: ['staff-investment', me.id, id], queryFn: () => investmentDetail(id), retry: false, staleTime: 0, refetchOnWindowFocus: false });
  const [reason, setReason] = useState('');
  const [confirmed, setConfirmed] = useState(false);
  const [action, setAction] = useState<'approve' | 'reject' | null>(null);
  const save = useMutation({
    mutationFn: (v: { version: number; action: 'approve' | 'reject' }) => decideInvestment(id, { ...v, ...(reason.trim() ? { reason: reason.trim() } : {}), ...(v.action === 'approve' ? { consentConfirmed: confirmed } : {}) }),
    onSuccess: onClose,
    // The Wallet, the holdings and the room left in the deal all changed.
    onSettled: () => Promise.all(['staff-investments', 'staff-investment', 'investment-options', 'investor-wallet', 'investor-investments', 'investor-transactions', 'investor-statement', 'investor'].map((key) => qc.invalidateQueries({ queryKey: [key, me.id] }))),
  });
  const busy = save.isPending || q.isFetching;
  const x = q.data;
  return (
    <Card title="Check investment">
      {q.isPending ? <Loading /> : q.error ? <ErrorNote error={q.error} /> : x && (
        <>
          <InvestmentFacts entry={x} />
          <EvidencePreview load={() => investmentConsent(id)} mime={x.consentMimeType} label="Signed consent" />
          {x.canDecide && (
            <>
              <label className="field"><span className="label">Reason (required to reject)</span><textarea rows={3} maxLength={1000} value={reason} disabled={save.isPending} onChange={(e) => setReason(e.target.value)} /></label>
              {x.canApprove && <label className="checkbox"><input type="checkbox" checked={confirmed} disabled={save.isPending} onChange={(e) => { setConfirmed(e.target.checked); setAction(null); }} /><span>I opened the consent: it is signed by <bdi>{x.partyLegalName}</bdi> and names this deal and {usd(x.amountCents)}.</span></label>}
              {action === null ? (
                <div>
                  <button type="button" className="btn btn-primary" disabled={!x.canApprove || !confirmed || busy} onClick={() => setAction('approve')}>Approve and invest</button>{' '}
                  <button type="button" className="btn btn-danger" disabled={!reason.trim() || busy} onClick={() => setAction('reject')}>Reject</button>
                </div>
              ) : (
                <div role="group" aria-label="Confirm decision">
                  <p>{action === 'approve' ? `${usd(x.amountCents)} will move from the Wallet of ${x.partyName} into ${x.listingNumber}. This cannot be undone here.` : 'No money moves. The entry is closed.'}</p>
                  <button type="button" className={`btn ${action === 'approve' ? 'btn-primary' : 'btn-danger'}`} disabled={busy || (action === 'reject' && !reason.trim())} onClick={() => save.mutate({ version: x.version, action })}>Confirm: {action}</button>{' '}
                  <button type="button" className="btn btn-secondary" disabled={save.isPending} onClick={() => setAction(null)}>Back</button>
                </div>
              )}
            </>
          )}
        </>
      )}
      {save.error && <ErrorNote error={save.error} />}
      <p><button type="button" className="btn btn-secondary" disabled={save.isPending} onClick={onClose}>Close</button></p>
    </Card>
  );
}
