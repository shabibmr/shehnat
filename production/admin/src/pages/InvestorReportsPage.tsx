import { useQuery } from '@tanstack/react-query';
import { Link, useSearchParams } from 'react-router';
import { investorStatement, moneyGroups, type InvestorStatement } from '../api/investors';
import { useMe } from '../auth/auth';
import { InvestorMoneyPage, Table } from '../components/InvestorMoney';
import { Card, ErrorNote, Loading } from '../components/ui';
import { usd } from '../lib/format';
import '../styles/review-queue.css';
import { ExportButtons } from '../components/ExportButtons';
import { investorStatementReport } from '../lib/reports';

const day = /^\d{4}-\d{2}-\d{2}$/;
/** This calendar month so far, in UTC like every date on these pages. */
export function statementPeriod(params: URLSearchParams, now = new Date()): { from: string; to: string } {
  const today = now.toISOString().slice(0, 10);
  const from = params.get('from') ?? '', to = params.get('to') ?? '';
  return { from: day.test(from) ? from : `${today.slice(0, 8)}01`, to: day.test(to) ? to : today };
}

export function StatementView({ id, data }: { id: string; data: InvestorStatement }) {
  const link = (query: Record<string, string>) => `/investors/${id}/transactions?${new URLSearchParams({ from: data.from, to: data.to, ...query })}`;
  const sum = (key: 'inCents' | 'outCents') => data.groups.reduce((a, g) => a + BigInt(g[key]), 0n);
  const t = data.dealTotals;
  return (
    <>
      <Card title="Account statement">
        <Table
          head={['Movement', 'In', 'Out', 'Balance']}
          empty=""
          rows={[
            { key: 'opening', cells: [`Opening balance, ${data.from}`, '', '', usd(data.openingCents)] },
            ...data.groups.map((g) => ({ key: g.group, cells: [<Link to={link({ group: g.group })}>{moneyGroups[g.group]} ({g.count})</Link>, usd(g.inCents), usd(g.outCents), ''] })),
            { key: 'closing', cells: [<strong>Closing balance, {data.to}</strong>, usd(sum('inCents')), usd(sum('outCents')), <strong>{usd(data.closingCents)}</strong>] },
          ]}
        />
        <p><Link to={link({})}>All transactions in this period</Link></p>
      </Card>
      <Card title="Investments and returns">
        <p className="muted">Only what was invested, refunded or settled in this period.</p>
        <Table
          head={['Deal', 'Invested', 'Refunded', 'Paid out', 'Profit or loss']}
          empty="Nothing was invested, refunded or settled in this period."
          rows={data.deals.length === 0 ? [] : [
            ...data.deals.map((d, i) => ({ key: `${d.listingId}-${i}`, cells: [<Link to={link({ listing: d.listingId })}>{d.listingNumber} · {d.name}</Link>, usd(d.investedCents), usd(d.refundedCents), usd(d.paidOutCents), usd(d.resultCents)] })),
            { key: 'total', cells: [<strong>Total</strong>, usd(t.investedCents), usd(t.refundedCents), usd(t.paidOutCents), usd(t.resultCents)] },
          ]}
        />
      </Card>
    </>
  );
}

function Reports({ id }: { id: string }) {
  const me = useMe();
  const [params, setParams] = useSearchParams();
  const { from, to } = statementPeriod(params);
  const reversed = from > to;
  const q = useQuery({ queryKey: ['investor-statement', me.id, id, from, to], queryFn: () => investorStatement(id, from, to), enabled: !reversed, retry: false });
  const set = (key: 'from' | 'to', value: string) => value && setParams({ from, to, [key]: value });
  return (
    <>
      <section className="card review-queue-filters" aria-label="Report period">
        <label className="field"><span className="label">From (UTC)</span><input type="date" value={from} onChange={(e) => set('from', e.target.value)} /></label>
        <label className="field"><span className="label">To (UTC)</span><input type="date" value={to} onChange={(e) => set('to', e.target.value)} /></label>
      </section>
      <ExportButtons report="investor-statement" name="Investor statement" entityId={id} disabled={reversed} build={() => investorStatementReport(id, from, to)} />
      {reversed ? <p role="alert" className="error-text">The From date is after the To date.</p> : q.isPending ? <Loading /> : q.error ? <ErrorNote error={q.error} /> : <StatementView id={id} data={q.data} />}
    </>
  );
}

export const InvestorReportsPage = () => <InvestorMoneyPage title="Reports">{(id) => <Reports id={id} />}</InvestorMoneyPage>;
