import { useQuery } from '@tanstack/react-query';
import { Link } from 'react-router';
import { api } from '../api/endpoints';
import { Empty, ErrorNote, Loading, Page, Status } from '../components/ui';
import { usd } from '../lib/format';
import { ExportButtons } from '../components/ExportButtons';
import { listingsReport } from '../lib/reports';

export function ListingsPage() {
  const q = useQuery({ queryKey: ['staff-listings'], queryFn: api.staffListings });
  return (
    <Page title="Listings in review" actions={<ExportButtons report="listings-in-review" name="Listings in review" build={() => listingsReport()} />}>
      {q.isPending ? (
        <Loading />
      ) : q.error ? (
        <ErrorNote error={q.error} />
      ) : !q.data.items.length ? (
        <Empty>No listings are in review.</Empty>
      ) : (
        <div className="table-wrap">
          <table className="table">
            <thead>
              <tr>
                <th scope="col">Listing</th>
                <th scope="col">Name</th>
                <th scope="col">Status</th>
                <th scope="col" className="num">Funding target</th>
                <th scope="col" className="num">Expected sale</th>
                <th scope="col" className="num">Cycle</th>
              </tr>
            </thead>
            <tbody>
              {q.data.items.map((l) => (
                <tr key={l.id}>
                  <td className="mono">
                    <Link to={`/listings/${l.id}`}>{l.listing_number}</Link>
                  </td>
                  <td>{l.name}{l.shareholder?.shareholderListing&&<div><Status value="shareholder_listing"/></div>}{l.shareholder?.waiverRequested&&<div className="muted small">{l.shareholder.financialExecutionEnabled?'Waiver authorized · not funded':'Waiver authorized · execution blocked'}</div>}</td>
                  <td><Status value={l.status} /></td>
                  <td className="num">{usd(l.funding_target_cents)}</td>
                  <td className="num">{usd(l.expected_sale_cents)}</td>
                  <td className="num">{l.cycle_days} days</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </Page>
  );
}
