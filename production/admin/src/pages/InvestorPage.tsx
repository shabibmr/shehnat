import { useMutation, useQuery } from '@tanstack/react-query';
import { Link, useNavigate, useParams } from 'react-router';
import { startBrokerRegistration } from '../api/brokerRegistrations';
import { ApiError } from '../api/client';
import { subjectLabel } from '../api/endpoints';
import { investorProfile, type InvestorProfile } from '../api/investors';
import { useMe } from '../auth/auth';
import { InvestorTabs, Rows, Table } from '../components/InvestorMoney';
import { Card, Empty, ErrorNote, Loading, Page, Status } from '../components/ui';
import { dateTime, humanize, usd } from '../lib/format';
import { ExportButtons } from '../components/ExportButtons';
import { investorProfileReport } from '../lib/reports';

/** The server sends null for a group this staff member may not see. */
const NoAccess = () => <Empty>Your role cannot see this.</Empty>;

const roleName = (role: string) => (role === 'manager' ? 'Deal Broker' : humanize(role));

export function InvestorDetails({ data }: { data: InvestorProfile }) {
  const { account: a, identity: i, applications, documents, bankAccounts, money } = data;
  const today = new Date().toISOString().slice(0, 10);
  const address = i?.address;
  return (
    <>
      <Card title="Account">
        <Rows
          rows={[
            ['Investor number', <bdi className="mono">{a.partyNumber}</bdi>],
            ['Display name', <bdi>{a.displayName}</bdi>],
            ['Email', <><bdi>{a.email}</bdi> · {a.emailVerifiedAt ? 'Verified' : 'Not verified'}</>],
            ['Account status', <Status value={a.status} />],
            ['Login status', <Status value={a.loginStatus} />],
            ['KYC status', <Status value={a.kycStatus} />],
            ['KYC approved', dateTime(a.kycVerifiedAt)],
            ['ID expires', a.idExpiryDate ? `${a.idExpiryDate}${a.idExpiryDate < today ? ' · Expired' : ''}` : 'Not recorded'],
            ['Roles', a.roles.map((r) => `${roleName(r.role)} (${humanize(r.status).toLowerCase()})`).join(', ') || 'None yet'],
            ['Active restrictions', String(a.activeRestrictions)],
            ['Language', a.preferredLanguage],
            ['Joined', dateTime(a.createdAt)],
          ]}
        />
      </Card>
      <Card title="Money">
        {money ? <Rows rows={[['Wallet balance', usd(money.walletBalanceCents)], ['Invested, less refunds', usd(money.investedCents)]]} /> : <NoAccess />}
      </Card>
      <Card title="Identity">
        {i ? (
          <Rows
            rows={[
              ['Legal name', <bdi>{[i.firstName, i.middleName, i.lastName].filter(Boolean).join(' ')}</bdi>],
              ['Date of birth', i.dateOfBirth],
              ['Nationality', i.nationality],
              ['Country of residence', i.residence],
            ]}
          />
        ) : <NoAccess />}
      </Card>
      <Card title="Contact and address">
        {i ? (
          <Rows
            rows={[
              ['Mobile', i.mobile && <><bdi>{i.mobile.value}</bdi> · {i.mobile.verifiedAt ? `Verified ${dateTime(i.mobile.verifiedAt)}` : 'Not verified'}</>],
              ['Address', address && <bdi>{[address.line1, address.line2, address.city, address.region, address.postalCode, address.country].filter(Boolean).join(', ')}</bdi>],
            ]}
          />
        ) : <NoAccess />}
      </Card>
      <Card title="Financial background">
        {i ? <Rows rows={[['Occupation', i.occupation], ['Source of funds', i.sourceOfFunds]]} /> : <NoAccess />}
      </Card>
      <Card title="KYC and registration history">
        {applications ? (
          <Table
            head={['Application', 'Type', 'Status', 'Submitted', 'ID expiry', 'Reason', 'Review']}
            empty="No applications yet."
            rows={applications.map((x) => ({
              key: x.id,
              cells: [
                <bdi className="mono">{x.applicationNumber}</bdi>, subjectLabel(x.type), <Status value={x.status} />, dateTime(x.submittedAt),
                x.idExpiryDate ?? '—', x.decisionReason ?? '—',
                x.pendingRequestId ? <Link to={`/approvals?type=${x.type}`}>Waiting in Review queue</Link> : '—',
              ],
            }))}
          />
        ) : <NoAccess />}
      </Card>
      <Card title="KYC documents">
        {documents ? (
          <>
            <p className="muted">Files open only inside an assigned KYC review, where each download is recorded.</p>
            <Table
              head={['Document', 'Status', 'Virus scan', 'Uploaded', 'Uploaded by']}
              empty="No documents uploaded."
              rows={documents.map((d) => ({ key: d.id, cells: [humanize(d.type), <Status value={d.status} />, humanize(d.scanStatus), dateTime(d.createdAt), d.uploadedByStaff ? <bdi>{d.uploadedByStaff} (staff)</bdi> : 'The investor'] }))}
            />
          </>
        ) : <NoAccess />}
      </Card>
      <Card title="Bank accounts">
        {bankAccounts ? (
          <>
            <Table
              head={['Bank', 'Country', 'Ending', 'Status', 'Default', 'Added']}
              empty="No bank accounts."
              rows={bankAccounts.map((b) => ({
                key: b.id,
                cells: [<bdi>{b.bankName}</bdi>, b.country, b.lastFour ?? '—', <Status value={b.status} />, b.isDefault ? 'Yes' : 'No', dateTime(b.createdAt)],
              }))}
            />
            <p><Link to="/bank-accounts">Open bank account verification</Link></p>
          </>
        ) : <NoAccess />}
      </Card>
    </>
  );
}

function RegisterAsBroker({ id }: { id: string }) {
  const navigate = useNavigate();
  const open = () => void navigate(`/brokers/registrations/${id}`);
  const start = useMutation({
    mutationFn: () => startBrokerRegistration(id),
    onSuccess: open,
    onError: (e) => { if (e instanceof ApiError && e.code === 'registration_exists') open(); },
  });
  return <>
    <button type="button" className="btn btn-secondary" disabled={start.isPending} onClick={() => start.mutate()}>Register as Deal Broker</button>
    {start.error && <ErrorNote error={start.error} />}
  </>;
}

export function InvestorPage() {
  const { id = '' } = useParams();
  const me = useMe();
  // Each read is audited on the server, so do not repeat it just because the window regained focus.
  const q = useQuery({ queryKey: ['investor', me.id, id], queryFn: () => investorProfile(id), retry: false, refetchOnWindowFocus: false });
  return (
    <Page
      title={q.data ? q.data.account.displayName : 'Investor'}
      actions={q.data && <>
        {me.permissions.includes('application.review') && <Link className="btn btn-primary" to={`/investors/${q.data.partyId}/kyc`}>Prepare KYC</Link>}
        {me.permissions.includes('application.review') && !q.data.account.roles.some((r) => r.role === 'manager') && <RegisterAsBroker id={q.data.partyId} />}
        {me.canReopenRegistrations === true && <Link className="btn btn-secondary" to={`/audit-log?entityId=${q.data.partyId}`}>Audit log</Link>}
      </>}
    >
      <p><Link to="/investors/directory">Back to the directory</Link></p>
      <InvestorTabs id={id} />
      {q.isPending ? <Loading /> : q.error ? <ErrorNote error={q.error} /> : (
        <>
          <ExportButtons report="investor-profile" name="Investor profile" entityId={id} build={() => investorProfileReport(id)} />
          <InvestorDetails data={q.data} />
        </>
      )}
    </Page>
  );
}
