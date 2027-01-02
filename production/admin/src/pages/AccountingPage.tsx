import { useQuery } from '@tanstack/react-query';
import { financialOverview } from '../api/financialOverview';
import { useMe } from '../auth/auth';
import { Card, Empty, ErrorNote, Loading, Status } from '../components/ui';
import { dateTime, humanize, usd } from '../lib/format';
import { SectionPage } from './SectionPage';
import { ExportButtons } from '../components/ExportButtons';
import { ledgerBalancesReport } from '../lib/reports';

function Balances() {
  const q = useQuery({ queryKey: ['financial-overview'], queryFn: financialOverview.financial, retry: false });
  const entries = Object.entries(q.data?.accountBalancesCents ?? {});
  return (
    <Card title="Ledger balances by account type">
      {q.isPending ? (
        <Loading />
      ) : q.error ? (
        <ErrorNote error={q.error} />
      ) : (
        <>
          <ExportButtons report="ledger-balances" name="Ledger balances" build={() => ledgerBalancesReport()} />
          <p className="muted">
            As of {dateTime(q.data.asOf)} · <Status value={q.data.reconciliationStatus} />. External clearing is excluded, so
            this is not a trial balance.
          </p>
          {entries.length ? (
            <dl className="details">
              {entries.map(([kind, value]) => (
                <div className="details-row" key={kind}>
                  <dt>{humanize(kind)}</dt>
                  <dd>{usd(value)}</dd>
                </div>
              ))}
            </dl>
          ) : (
            <Empty>No balances recorded.</Empty>
          )}
        </>
      )}
    </Card>
  );
}

export function AccountingPage() {
  const allowed = useMe().permissions.includes('treasury.manage');
  return <SectionPage to="/accounting">{allowed ? <Balances /> : undefined}</SectionPage>;
}
