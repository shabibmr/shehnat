import { useState } from 'react';
import { useQuery } from '@tanstack/react-query';
import { Link, useSearchParams } from 'react-router';
import { investorDirectory, investorFilters, investorQuery } from '../api/investors';
import { useMe } from '../auth/auth';
import { Empty, ErrorNote, Loading, Page, Status } from '../components/ui';
import { humanize } from '../lib/format';
import '../styles/review-queue.css';
import { ExportButtons } from '../components/ExportButtons';
import { investorsReport } from '../lib/reports';

const labels = { status: 'Account status', kyc: 'KYC status', expiry: 'ID expiry' };
const optionLabel = (value: string) => (value === 'expiring' ? 'Expires within 30 days' : humanize(value));

// Filters live in the URL, so the hub can link to them and Back returns to the same list.
export function InvestorsPage() {
  const [params] = useSearchParams();
  const filters = investorQuery(params).toString();
  return (
    <Page title="Investor directory">
      <p className="muted">Every customer is listed, newest first. Approving identity KYC makes a customer an investor, so Deal Brokers appear here too.</p>
      <Directory key={filters} filters={filters} />
    </Page>
  );
}

function Directory({ filters }: { filters: string }) {
  const me = useMe();
  const [, setParams] = useSearchParams();
  const current = new URLSearchParams(filters);
  const [search, setSearch] = useState(current.get('search') ?? '');
  const [cursors, setCursors] = useState<(string | null)[]>([null]);
  const cursor = cursors.at(-1) ?? null;
  const q = useQuery({
    queryKey: ['investors', me.id, filters, cursor],
    queryFn: () => investorDirectory(filters, cursor),
    retry: false,
  });
  const apply = (key: string, value: string) => {
    const next = new URLSearchParams(filters);
    if (value) next.set(key, value);
    else next.delete(key);
    setParams(next);
  };
  return (
    <>
      <form
        className="card review-queue-filters"
        aria-label="Investor filters"
        onSubmit={(e) => {
          e.preventDefault();
          apply('search', search.trim());
        }}
      >
        <label className="field">
          <span className="label">Investor number, name or email</span>
          <input type="search" value={search} maxLength={200} onChange={(e) => setSearch(e.target.value)} />
        </label>
        <button type="submit" className="btn btn-primary">Search</button>
        {(['status', 'kyc', 'expiry'] as const).map((key) => (
          <label className="field" key={key}>
            <span className="label">{labels[key]}</span>
            <select value={current.get(key) ?? ''} onChange={(e) => apply(key, e.target.value)}>
              <option value="">Any</option>
              {investorFilters[key].map((value) => (
                <option key={value} value={value}>{optionLabel(value)}</option>
              ))}
            </select>
          </label>
        ))}
        <button type="button" className="btn btn-secondary" disabled={!filters} onClick={() => setParams({})}>Clear filters</button>
      </form>
      <ExportButtons report="investors" name="Investor directory" build={() => investorsReport(filters)} />
      {q.isPending ? (
        <Loading />
      ) : q.error ? (
        <ErrorNote error={q.error} />
      ) : !q.data.items.length ? (
        <Empty>{filters ? 'No investors match these filters.' : 'No investors yet.'}</Empty>
      ) : (
        <div className="table-wrap">
          <table className="table">
            <thead>
              <tr>
                <th scope="col">Number</th>
                <th scope="col">Name</th>
                <th scope="col">Email</th>
                <th scope="col">Account</th>
                <th scope="col">KYC</th>
                <th scope="col">ID expires</th>
              </tr>
            </thead>
            <tbody>
              {q.data.items.map((i) => (
                <tr key={i.partyId}>
                  <td className="mono"><Link to={`/investors/${i.partyId}`}>{i.partyNumber}</Link></td>
                  <td><bdi>{i.displayName}</bdi>{i.dealBroker && <div className="muted">Also a Deal Broker</div>}</td>
                  <td><bdi>{i.email}</bdi></td>
                  <td><Status value={i.status} /></td>
                  <td><Status value={i.kycStatus} /></td>
                  <td>{i.idExpiryDate ?? '—'}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
      <div className="review-queue-filters" aria-label="Directory pagination">
        <button type="button" className="btn btn-secondary" disabled={cursors.length === 1 || q.isFetching} onClick={() => setCursors((c) => c.slice(0, -1))}>Previous page</button>
        <button
          type="button"
          className="btn btn-secondary"
          disabled={!q.data?.nextCursor || q.isFetching}
          onClick={() => {
            const next = q.data?.nextCursor;
            if (next) setCursors((c) => [...c, next]);
          }}
        >
          Next page
        </button>
      </div>
    </>
  );
}
