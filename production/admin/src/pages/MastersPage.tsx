import { useState } from 'react';
import { useQuery } from '@tanstack/react-query';
import { api } from '../api/endpoints';
import { useMe } from '../auth/auth';
import { MasterDataEditor } from '../components/MasterDataEditor';
import { Card, Empty, ErrorNote, Loading } from '../components/ui';
import { SectionPage } from './SectionPage';
import { ExportButtons } from '../components/ExportButtons';
import { countriesReport } from '../lib/reports';

function Countries() {
  const q = useQuery({ queryKey: ['meta', 'countries'], queryFn: api.countries });
  const [search, setSearch] = useState('');
  const matches = q.data?.items.filter((c) => c.name.toLowerCase().includes(search.trim().toLowerCase())) ?? [];
  return (
    <Card title="Countries">
      {q.isPending ? (
        <Loading />
      ) : q.error ? (
        <ErrorNote error={q.error} />
      ) : (
        <>
          <ExportButtons report="countries" name="Countries" build={() => countriesReport(search)} />
          <label className="field">
            <span className="label">Search countries</span>
            <input type="search" value={search} onChange={(e) => setSearch(e.target.value)} />
          </label>
          {matches.length ? (
            <details>
              <summary>
                {matches.length} of {q.data.items.length} countries
              </summary>
              <ul className="list">
                {matches.map((c) => (
                  <li key={c.id}>{c.name}</li>
                ))}
              </ul>
            </details>
          ) : (
            <Empty>No country matches.</Empty>
          )}
        </>
      )}
    </Card>
  );
}

// Master-data commands are separately authorized by the server.
export function MastersPage() {
  const me = useMe();
  const owner = me.canReopenRegistrations === true && me.permissions.includes('settings.manage');
  return (
    <SectionPage to="/masters">
      <Countries />
      {owner ? <MasterDataEditor /> : <p className="muted">Restrictions, goods and categories are managed by the owner.</p>}
    </SectionPage>
  );
}
