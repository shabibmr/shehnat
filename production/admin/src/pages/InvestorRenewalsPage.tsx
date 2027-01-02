import { useQuery } from '@tanstack/react-query';
import { Link } from 'react-router';
import { approvalQueuePage } from '../api/approvalQueue';
import { investorDirectory } from '../api/investors';
import { useMe } from '../auth/auth';
import { Card, Empty, ErrorNote, Loading, Page } from '../components/ui';
import { dateTime } from '../lib/format';
import { ExportButtons } from '../components/ExportButtons';
import { renewalsReport } from '../lib/reports';

function Waiting() {
  const me = useMe();
  const q = useQuery({
    queryKey: ['approvals', 'renewals', me.id],
    queryFn: () => approvalQueuePage('kyc_renewal', 'all', null),
    retry: false,
  });
  return (
    <Card title="Waiting for review">
      {q.isPending ? (
        <Loading />
      ) : q.error ? (
        <ErrorNote error={q.error} />
      ) : !q.data.items.length ? (
        <Empty>No renewals are waiting.</Empty>
      ) : (
        <div className="table-wrap">
          <table className="table">
            <thead><tr><th scope="col">Investor</th><th scope="col">Submitted</th><th scope="col">Assigned</th></tr></thead>
            <tbody>
              {q.data.items.map((r) => (
                <tr key={r.id}>
                  <td><bdi>{r.applicant_name ?? 'Unnamed applicant'}</bdi></td>
                  <td>{dateTime(r.requested_at)}</td>
                  <td>{r.assigned_to === null ? 'Nobody' : r.assigned_to === me.id ? 'You' : 'Another reviewer'}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
      <p><Link to="/approvals?type=kyc_renewal">Assign and review in the Review queue</Link></p>
    </Card>
  );
}

function Expiry({ title, expiry, empty }: { title: string; expiry: 'expiring' | 'expired'; empty: string }) {
  const me = useMe();
  const filters = `kyc=approved&expiry=${expiry}`;
  const q = useQuery({
    queryKey: ['investors', me.id, filters, null],
    queryFn: () => investorDirectory(filters, null),
    retry: false,
  });
  return (
    <Card title={title}>
      {q.isPending ? (
        <Loading />
      ) : q.error ? (
        <ErrorNote error={q.error} />
      ) : !q.data.items.length ? (
        <Empty>{empty}</Empty>
      ) : (
        <>
          <div className="table-wrap">
            <table className="table">
              <thead><tr><th scope="col">Number</th><th scope="col">Name</th><th scope="col">Email</th><th scope="col">ID expires</th></tr></thead>
              <tbody>
                {q.data.items.map((i) => (
                  <tr key={i.partyId}>
                    <td className="mono"><Link to={`/investors/${i.partyId}`}>{i.partyNumber}</Link></td>
                    <td><bdi>{i.displayName}</bdi></td>
                    <td><bdi>{i.email}</bdi></td>
                    <td>{i.idExpiryDate}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
          {q.data.hasMore && <p><Link to={`/investors/directory?${filters}`}>See all in the directory</Link></p>}
        </>
      )}
    </Card>
  );
}

export function InvestorRenewalsPage() {
  const me = useMe();
  return (
    <Page title="KYC renewals">
      <p className="muted">
        Investors are reminded 30 and 7 days before their ID expires. After expiry they cannot make new investments until a
        renewal is approved. Existing investments, returns and withdrawals continue.
      </p>
      <ExportButtons report="kyc-renewals" name="KYC renewals" build={() => renewalsReport(me.id)} />
      <Waiting />
      <Expiry title="Expired" expiry="expired" empty="No approved investor has an expired ID." />
      <Expiry title="Expires within 30 days" expiry="expiring" empty="No ID expires in the next 30 days." />
    </Page>
  );
}
