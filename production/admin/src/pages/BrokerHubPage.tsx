import { useQuery } from '@tanstack/react-query';
import { Link } from 'react-router';
import { brokerOverview } from '../api/dealBrokers';
import { useMe } from '../auth/auth';
import { ExportButtons } from '../components/ExportButtons';
import { Card, Empty, ErrorNote, Loading } from '../components/ui';
import { brokerHubSections, type HubRow } from '../lib/brokerHub';
import { dateTime, usd } from '../lib/format';
import { brokerHubReport } from '../lib/reports';
import { SectionPage } from './SectionPage';
import '../styles/deal-brokers.css';

// Never zero for a number that could not be computed.
function value(row: HubRow) {
  if ('count' in row) return row.count ?? 'Unavailable';
  return row.cents === null ? 'Unavailable' : <bdi>{usd(row.cents)}</bdi>;
}

function Tiles() {
  const q = useQuery({ queryKey: ['broker-hub', useMe().id], queryFn: brokerOverview, retry: false, gcTime: 0 });
  if (q.isPending) return <Loading />;
  if (q.error) return <><ErrorNote error={q.error} /><button type="button" className="btn btn-secondary" onClick={() => void q.refetch()}>Try again</button></>;
  return (
    <>
      <p className="muted">As of {dateTime(q.data.asOf)}</p>
      <div className="broker-actions">
        <button type="button" className="btn btn-secondary" disabled={q.isFetching} onClick={() => void q.refetch()}>Refresh</button>
      </div>
      <ExportButtons report="broker-hub" name="Broker Hub" build={() => brokerHubReport()} />
      {brokerHubSections(q.data).map((section) => (
        <Card title={section.title} key={section.title}>
          {section.note && <p className="muted">{section.note}</p>}
          <dl className="details">
            {section.rows.map((row) => (
              <div className="details-row" key={row.label}>
                <dt><Link to={row.to}>{row.label}</Link></dt>
                <dd>{value(row)}</dd>
              </div>
            ))}
          </dl>
        </Card>
      ))}
    </>
  );
}

export function BrokerHubPage() {
  const me = useMe();
  return (
    <SectionPage to="/brokers">
      {me.canReopenRegistrations === true ? <Tiles /> : <Card><Empty>The Broker Hub is for the owner only.</Empty></Card>}
    </SectionPage>
  );
}
