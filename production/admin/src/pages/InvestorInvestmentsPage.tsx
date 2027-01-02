import { useQuery } from '@tanstack/react-query';
import { Link } from 'react-router';
import { investorInvestments, type InvestorInvestments } from '../api/investors';
import { useMe } from '../auth/auth';
import { InvestorMoneyPage, Rows, Table } from '../components/InvestorMoney';
import { Card, Empty, ErrorNote, Loading, Status } from '../components/ui';
import { dateTime, usd } from '../lib/format';
import { ExportButtons } from '../components/ExportButtons';
import { investorInvestmentsReport } from '../lib/reports';

type Holding = InvestorInvestments['items'][number];

function HoldingCard({ id, h }: { id: string; h: Holding }) {
  const settled = h.resultCents !== null;
  return (
    <Card title={`${h.listingNumber} · ${h.name}`}>
      <Rows
        rows={[
          ['Deal status', <Status value={h.status} />],
          ['Deal Broker', <bdi>{h.brokerName}</bdi>],
          ['Invested', `${usd(h.investedCents)}${h.contributionCount > 1 ? ` in ${h.contributionCount} parts` : ''}`],
          ...(h.refundedCents !== '0' ? [['Refunded', usd(h.refundedCents)] as [string, string]] : []),
          ...(h.estimatedProfitCents !== null
            ? [['Estimated profit or loss', `${usd(h.estimatedProfitCents)} (from the approved terms)`] as [string, string]]
            : []),
          ...(settled
            ? [['Paid out', usd(h.paidOutCents)], ['Actual profit or loss', usd(h.resultCents)], ['Settled', dateTime(h.settledAt)]] as [string, string][]
            : h.openCents !== '0' ? [['Actual profit or loss', 'Not settled yet']] as [string, string][] : []),
          ['Progress', h.stageName],
          ...(!settled && h.expectedEndAt ? [['Expected end', `${dateTime(h.expectedEndAt)}${h.late ? ' · Late' : ''}`] as [string, string]] : []),
        ]}
      />
      {h.shipments.length > 0 && (
        <Table
          head={['Shipment', 'Name', 'Progress']}
          empty=""
          rows={h.shipments.map((s) => ({ key: s.number, cells: [s.number, s.name ?? '—', s.stageName ?? '—'] }))}
        />
      )}
      <p><Link to={`/investors/${id}/transactions?listing=${h.listingId}`}>Transactions for this deal</Link></p>
    </Card>
  );
}

export function InvestmentsView({ id, data }: { id: string; data: InvestorInvestments }) {
  const t = data.totals;
  return (
    <>
      <Card title="Totals">
        <Rows
          rows={[
            ['Deals', t.dealCount], ['Invested', usd(t.investedCents)], ['Refunded', usd(t.refundedCents)], ['Still in deals', usd(t.openCents)],
            ['Paid out', usd(t.paidOutCents)], ['Actual profit or loss', usd(t.resultCents)],
          ]}
        />
      </Card>
      {data.items.length === 0 ? <Card><Empty>No investments yet.</Empty></Card> : data.items.map((h, i) => <HoldingCard key={`${h.listingId}-${i}`} id={id} h={h} />)}
    </>
  );
}

function Investments({ id }: { id: string }) {
  const me = useMe();
  const q = useQuery({ queryKey: ['investor-investments', me.id, id], queryFn: () => investorInvestments(id), retry: false });
  return q.isPending ? <Loading /> : q.error ? <ErrorNote error={q.error} /> : (
    <>
      <ExportButtons report="investor-investments" name="Investments" entityId={id} build={() => investorInvestmentsReport(id)} />
      <InvestmentsView id={id} data={q.data} />
    </>
  );
}

export const InvestorInvestmentsPage = () => <InvestorMoneyPage title="Investments">{(id) => <Investments id={id} />}</InvestorMoneyPage>;
