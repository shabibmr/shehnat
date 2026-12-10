import { useQuery } from '@tanstack/react-query';
import { api, type Setting } from '../api/endpoints';
import { Card, Empty, ErrorNote, Loading, Page } from '../components/ui';
import { humanize } from '../lib/format';

function display(v: unknown): string {
  if (v === null || v === undefined) return '—';
  if (typeof v === 'string' || typeof v === 'number' || typeof v === 'boolean') return String(v);
  return JSON.stringify(v);
}

// Read-only for now. The owner edits lists (blocked countries, prohibited
// goods, categories, default Exposure limit) once the backend adds those
// endpoints; money rules change only through an approved financial rule version.
export function SettingsPage() {
  const q = useQuery({ queryKey: ['settings'], queryFn: api.settings });

  const groups = new Map<string, Setting[]>();
  for (const s of q.data?.items ?? []) {
    const list = groups.get(s.category) ?? [];
    list.push(s);
    groups.set(s.category, list);
  }

  return (
    <Page title="Settings">
      <p className="muted">Platform settings, read-only. Editing is not available yet.</p>
      {q.isPending ? (
        <Loading />
      ) : q.error ? (
        <ErrorNote error={q.error} />
      ) : !groups.size ? (
        <Empty>No settings are configured.</Empty>
      ) : (
        [...groups].map(([category, items]) => (
          <Card key={category} title={humanize(category)}>
            <div className="table-wrap">
              <table className="table">
                <thead>
                  <tr>
                    <th scope="col">Setting</th>
                    <th scope="col">Value</th>
                    <th scope="col">Type</th>
                    <th scope="col">Editable</th>
                    <th scope="col" className="num">Version</th>
                  </tr>
                </thead>
                <tbody>
                  {items.map((s) => (
                    <tr key={s.key}>
                      <td className="mono">{s.key}</td>
                      <td>{display(s.value)}</td>
                      <td>{s.value_type}</td>
                      <td>{s.is_editable ? 'Yes' : 'No'}</td>
                      <td className="num">{s.version}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </Card>
        ))
      )}
    </Page>
  );
}
