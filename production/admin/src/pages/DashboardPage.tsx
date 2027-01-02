import { useQuery } from '@tanstack/react-query';
import { api } from '../api/endpoints';
import { Card, Empty, ErrorNote, Loading } from '../components/ui';
import { dateTime, humanize } from '../lib/format';
import { SectionPage, useAdmin } from './SectionPage';
import { ExportButtons } from '../components/ExportButtons';
import { platformReport } from '../lib/reports';

function Counts({ title, values }: { title: string; values: Record<string, string> }) {
  const entries = Object.entries(values);
  return (
    <Card title={title}>
      {entries.length ? (
        <dl className="details">
          {entries.map(([key, count]) => (
            <div className="details-row" key={key}>
              <dt>{humanize(key)}</dt>
              <dd>{count}</dd>
            </div>
          ))}
        </dl>
      ) : (
        <Empty>Nothing to count yet.</Empty>
      )}
    </Card>
  );
}

// The server returns this overview to the owner role only.
function Overview() {
  const q = useQuery({ queryKey: ['management-overview'], queryFn: api.managementOverview, retry: false });
  if (q.isPending) return <Loading />;
  if (q.error) return <ErrorNote error={q.error} />;
  return (
    <>
      <ExportButtons report="platform-overview" name="Platform overview" build={() => platformReport()} />
      <p className="muted">As of {dateTime(q.data.asOf)}</p>
      <Counts title="Listings" values={q.data.listingStatuses} />
      <Counts title="Applications" values={q.data.applicationStatuses} />
      <Counts title="Live shipment steps" values={q.data.liveShipmentSteps} />
    </>
  );
}

export function DashboardPage() {
  const { ownerRole } = useAdmin();
  return <SectionPage to="/dashboard">{ownerRole ? <Overview /> : <p className="muted">Platform totals are visible to the owner.</p>}</SectionPage>;
}
