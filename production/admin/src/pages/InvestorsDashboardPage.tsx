import { useQuery } from '@tanstack/react-query';
import { Link } from 'react-router';
import { approvalQueuePage } from '../api/approvalQueue';
import { bankQueue } from '../api/bankAccounts';
import { investorHub } from '../api/investors';
import { fundingQueue, topupList } from '../api/manualTopups';
import { useMe } from '../auth/auth';
import { Card, Empty, ErrorNote, Loading } from '../components/ui';
import { dateTime, humanize, usd } from '../lib/format';
import { SectionPage } from './SectionPage';
import { ExportButtons } from '../components/ExportButtons';
import { investorHubReport } from '../lib/reports';

type Count = { count: number; more: boolean };

/** One kind of waiting work. Counts the first server page only, shown as "n+" when there is more. */
function Waiting({ id, label, to, load, note }: { id: string; label: string; to: string; load: () => Promise<Count>; note?: string }) {
  const q = useQuery({ queryKey: ['investor-waiting', useMe().id, id], queryFn: load, retry: false });
  return (
    <div className="details-row">
      <dt>
        <Link to={to}>{label}</Link>
        {note && <div className="muted">{note}</div>}
      </dt>
      <dd>{q.isPending ? <Loading /> : q.error ? <ErrorNote error={q.error} /> : `${q.data.count}${q.data.more ? '+' : ''}`}</dd>
    </div>
  );
}

const queueCount = (type: string) => async (): Promise<Count> => {
  const page = await approvalQueuePage(type, 'all', null);
  return { count: page.items.length, more: page.hasMore };
};
const pageCount = (page: { items: unknown[]; nextCursor?: string | null }): Count => ({ count: page.items.length, more: Boolean(page.nextCursor) });

function Totals() {
  const q = useQuery({ queryKey: ['investor-hub', useMe().id], queryFn: investorHub, retry: false });
  if (q.isPending) return <Loading />;
  if (q.error) return <ErrorNote error={q.error} />;
  const { money } = q.data;
  const rows: [string, string, string][] = [
    ['All investors', q.data.total, ''],
    ...Object.entries(q.data.kycStatuses).map(([kyc, count]): [string, string, string] => [`KYC ${humanize(kyc).toLowerCase()}`, count, `kyc=${kyc}`]),
    ['ID expires within 30 days', q.data.idExpiring, 'expiry=expiring'],
    ['ID expired', q.data.idExpired, 'expiry=expired'],
  ];
  return (
    <>
      <ExportButtons report="investor-summary" name="Investor summary" build={() => investorHubReport()} />
      <Card title="Investors">
        <p className="muted">Counts every customer, Deal Brokers included. As of {dateTime(q.data.asOf)}</p>
        <dl className="details">
          {rows.map(([label, count, filter]) => (
            <div className="details-row" key={label}>
              <dt><Link to={`/investors/directory${filter && `?${filter}`}`}>{label}</Link></dt>
              <dd>{count}</dd>
            </div>
          ))}
          <div className="details-row"><dt>Suspended or closed</dt><dd>{q.data.suspended}</dd></div>
        </dl>
      </Card>
      {money && (
        <Card title="Investor money">
          <dl className="details">
            <div className="details-row"><dt>Wallet balances</dt><dd>{usd(money.walletBalanceCents)}</dd></div>
            <div className="details-row"><dt>Invested, less refunds</dt><dd>{usd(money.investedCents)}</dd></div>
            <div className="details-row"><dt><Link to="/treasury">Outstanding withdrawals</Link></dt><dd>{money.withdrawalCount} · {usd(money.withdrawalCents)}</dd></div>
          </dl>
        </Card>
      )}
    </>
  );
}

export function InvestorsDashboardPage() {
  const me = useMe();
  const review = me.permissions.includes('application.review');
  const bank = me.permissions.includes('bank.verify');
  const treasury = me.permissions.includes('treasury.manage');
  return (
    <SectionPage to="/investors">
      <Card title="Waiting for approval">
        {review || bank || treasury ? (
          <dl className="details">
            {review && (
              <>
                <Waiting id="kyc" label="Identity KYC" to="/approvals?type=identity_kyc" load={queueCount('identity_kyc')} />
                <Waiting id="renewal" label="KYC renewals" to="/approvals?type=kyc_renewal" load={queueCount('kyc_renewal')} />
              </>
            )}
            {bank && <Waiting id="bank" label="Bank accounts" to="/bank-accounts" load={async () => pageCount(await bankQueue('pending', null))} note="All customers." />}
            {treasury && (
              <>
                <Waiting id="funding" label="Top-up requests from investors" to="/manual-topups" load={async () => pageCount(await fundingQueue())} />
                <Waiting id="topups" label="Recorded top-ups to approve" to="/manual-topups" load={async () => pageCount(await topupList('pending', null))} />
              </>
            )}
          </dl>
        ) : (
          <Empty>Your account has no investor approvals.</Empty>
        )}
      </Card>
      {(review || treasury) && <Totals />}
    </SectionPage>
  );
}
