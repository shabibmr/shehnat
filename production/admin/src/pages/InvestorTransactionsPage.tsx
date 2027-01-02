import { useState } from 'react';
import { useQuery } from '@tanstack/react-query';
import { useSearchParams } from 'react-router';
import { investorTransaction, investorTransactions, moneyGroups, transactionQuery, type InvestorTransaction, type InvestorWallet, type MoneyGroup } from '../api/investors';
import { useMe } from '../auth/auth';
import { InvestorMoneyPage, Rows, Table } from '../components/InvestorMoney';
import { Card, ErrorNote, Loading, Status } from '../components/ui';
import { dateTime, humanize, usd } from '../lib/format';
import '../styles/review-queue.css';

const kinds: Record<string, string> = {
  wallet_topup: 'Bank top-up', wallet_topup_reversal: 'Top-up reversed', withdrawal_hold: 'Withdrawal requested', withdrawal_release: 'Withdrawal returned to Wallet',
  listing_investor_funding: 'Investment', listing_manager_funding: 'Deal Broker capital', listing_contribution_refund: 'Investment refunded',
  settlement_v11_distribution: 'Deal payout', settlement_late_recovery: 'Later recovery paid out',
};
const kindName = (kind: string) => kinds[kind] ?? humanize(kind);
const signed = (cents: string) => (cents.startsWith('-') ? usd(cents) : `+${usd(cents)}`);

export function WalletChecks({ wallet }: { wallet: InvestorWallet }) {
  const bad = wallet.checks.filter((c) => !c.matches);
  return (
    <Card title="Records against the ledger">
      <p role="status">{bad.length ? `${bad.map((c) => moneyGroups[c.group]).join(', ')}: records and ledger differ. Do not correct a balance by hand; take this to the owner.` : 'Every record matches what the ledger posted.'}</p>
      <Table
        head={['Type', 'From the records', 'Posted in the ledger', 'Check']}
        empty="Nothing to compare."
        rows={wallet.checks.map((c) => ({ key: c.group, cells: [moneyGroups[c.group], c.recordedCents === null ? 'No record type' : usd(c.recordedCents), usd(c.postedCents), c.matches ? 'Matches' : <strong className="error-text">Differs</strong>] }))}
      />
    </Card>
  );
}

export function TransactionFacts({ t }: { t: InvestorTransaction }) {
  return (
    <Rows
      rows={[
        ['Type', kindName(t.kind)], ['Amount', signed(t.amountCents)], ['Wallet after', usd(t.balanceAfterCents)], ['Posted', dateTime(t.postedAt)],
        ['Posted by', t.postedByInvestor ? 'The investor' : t.postedBy ? <bdi>{t.postedBy}</bdi> : 'Someone else or the system'],
        ['Ledger transaction', <bdi className="mono">{t.transactionId}</bdi>],
        ...(t.deal ? [['Deal', `${t.deal.number} · ${t.deal.name}`] as [string, string]] : []),
        ...(t.deposit ? [['Bank reference', t.deposit.bankReference], ['Payer', t.deposit.payerName], ['Received', t.deposit.receivedOn], ['Receiving account', t.deposit.receivingAccount]] as [string, string][] : []),
        ...(t.withdrawal ? [['Withdrawal status', humanize(t.withdrawal.status)], ['Bank account', `${t.withdrawal.bankName ?? '—'} ending ${t.withdrawal.lastFour ?? '—'}`], ['Bank reference', t.withdrawal.bankReference], ['Sent', t.withdrawal.sentOn]] as [string, string | null][] : []),
        ...(t.result ? [['Capital returned to', usd(t.result.capitalCents)], ['Profit or loss', usd(t.result.profitLossCents)], ['Payout', usd(t.result.payoutCents)]] as [string, string][] : []),
        ...(t.reversesTransactionId ? [['Reverses', <bdi className="mono">{t.reversesTransactionId}</bdi>] as [string, React.ReactNode]] : []),
        ...(t.reversedByTransactionId ? [['Reversed by', <bdi className="mono">{t.reversedByTransactionId}</bdi>] as [string, React.ReactNode]] : []),
        ['Ledger lines', t.lines.map((l) => `${humanize(l.account)} ${signed(l.amountCents)}`).join(' · ')],
      ]}
    />
  );
}

function Receipt({ id, transactionId, onClose }: { id: string; transactionId: string; onClose: () => void }) {
  const me = useMe();
  const q = useQuery({ queryKey: ['investor-transaction', me.id, id, transactionId], queryFn: () => investorTransaction(id, transactionId), retry: false });
  return (
    <Card title="Transaction details">
      {q.isPending ? <Loading /> : q.error ? <ErrorNote error={q.error} /> : <TransactionFacts t={q.data} />}
      <p><button type="button" className="btn btn-secondary" onClick={onClose}>Close</button></p>
    </Card>
  );
}

function Movements({ id, filters }: { id: string; filters: string }) {
  const me = useMe();
  const [, setParams] = useSearchParams();
  const current = new URLSearchParams(filters);
  const [cursors, setCursors] = useState<(string | null)[]>([null]);
  const [open, setOpen] = useState<string | null>(null);
  const cursor = cursors.at(-1) ?? null;
  const from = current.get('from') ?? '', to = current.get('to') ?? '', listing = current.get('listing');
  const reversed = !!from && !!to && from > to;
  const q = useQuery({ queryKey: ['investor-transactions', me.id, id, filters, cursor], queryFn: () => investorTransactions(id, filters, cursor), enabled: !reversed, retry: false });
  const apply = (key: string, value: string) => {
    const next = new URLSearchParams(filters);
    if (value) next.set(key, value);
    else next.delete(key);
    setParams(next);
  };
  const turn = (next: (string | null)[]) => { setOpen(null); setCursors(next); };
  return (
    <>
      <section className="card review-queue-filters" aria-label="Transaction filters">
        <label className="field"><span className="label">From (UTC)</span><input type="date" value={from} onChange={(e) => apply('from', e.target.value)} /></label>
        <label className="field"><span className="label">To (UTC)</span><input type="date" value={to} onChange={(e) => apply('to', e.target.value)} /></label>
        <label className="field"><span className="label">Type</span>
          <select value={current.get('group') ?? ''} onChange={(e) => apply('group', e.target.value)}>
            <option value="">All</option>
            {(Object.keys(moneyGroups) as MoneyGroup[]).map((g) => <option key={g} value={g}>{moneyGroups[g]}</option>)}
          </select>
        </label>
        {listing && <button type="button" className="btn btn-secondary" onClick={() => apply('listing', '')}>Show all deals</button>}
      </section>
      <Card title={listing ? 'Wallet transactions for one deal' : 'Wallet transactions'}>
        {reversed ? <p role="alert" className="error-text">The From date is after the To date.</p> : q.isPending ? <Loading /> : q.error ? <ErrorNote error={q.error} /> : (
          <>
            <p>{q.data.totals.count} transactions · In {usd(q.data.totals.inCents)} · Out {usd(q.data.totals.outCents)}</p>
            <Table
              head={['Posted', 'Type', 'Deal', 'Amount', 'Wallet after', 'Details']}
              empty="No transactions match."
              rows={q.data.items.map((t) => ({
                key: t.transactionId,
                cells: [
                  dateTime(t.postedAt), kindName(t.kind), t.deal ? <bdi>{t.deal.number} · {t.deal.name}</bdi> : '—', signed(t.amountCents), usd(t.balanceAfterCents),
                  <button type="button" className="btn btn-secondary btn-sm" aria-label={`Open ${kindName(t.kind)} ${signed(t.amountCents)}`} onClick={() => setOpen(t.transactionId)}>Open</button>,
                ],
              }))}
            />
            <p>
              <button type="button" className="btn btn-secondary" disabled={cursors.length === 1} onClick={() => turn(cursors.slice(0, -1))}>Newer</button>{' '}
              <button type="button" className="btn btn-secondary" disabled={!q.data.nextCursor} onClick={() => turn([...cursors, q.data.nextCursor])}>Older</button>
            </p>
          </>
        )}
      </Card>
      {open && <Receipt key={open} id={id} transactionId={open} onClose={() => setOpen(null)} />}
    </>
  );
}

function Transactions({ id, wallet }: { id: string; wallet: InvestorWallet }) {
  const [params] = useSearchParams();
  const filters = transactionQuery(params).toString();
  return (
    <>
      <Movements key={filters} id={id} filters={filters} />
      <Card title="Deposits and withdrawals">
        <p className="muted">The newest 50 requests, including those that have not moved money.</p>
        <Table
          head={['Created', 'Type', 'Amount', 'Status', 'Bank reference', 'Reason']}
          empty="No deposits or withdrawals."
          rows={wallet.requests.map((r) => ({ key: r.id, cells: [dateTime(r.createdAt), humanize(r.type), usd(r.amountCents), <Status value={r.status} />, r.reference ? <bdi>{r.reference}</bdi> : '—', r.reason ?? '—'] }))}
        />
      </Card>
      <WalletChecks wallet={wallet} />
    </>
  );
}

export const InvestorTransactionsPage = () => <InvestorMoneyPage title="Transactions">{(id, wallet) => <Transactions id={id} wallet={wallet} />}</InvestorMoneyPage>;
