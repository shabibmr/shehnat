import { ConfigurationCatalogue } from '../components/ConfigurationCatalogue';
import { ConfigurationProposals } from '../components/ConfigurationProposals';
import { ConfigurationTemplates } from '../components/ConfigurationTemplates';
import { useMe } from '../auth/auth';
import { ExposureEditor } from '../components/MasterDataEditor';
import { useQuery } from '@tanstack/react-query';
import { api, type Setting } from '../api/endpoints';
import { Card, Empty, ErrorNote, Loading, Page } from '../components/ui';
import { humanize } from '../lib/format';
import { ExportButtons } from '../components/ExportButtons';
import { settingsReport } from '../lib/reports';

function display(v: unknown): string {
  if (v === null || v === undefined) return '—';
  if (typeof v === 'string' || typeof v === 'number' || typeof v === 'boolean') return String(v);
  return JSON.stringify(v);
}

// Owner master-data commands are separately authorized by the server.
// Other settings remain read-only; financial rules require their own approval workflow.
export function SettingsPage() {
  const me = useMe();
  const owner = me.canReopenRegistrations === true && me.permissions.includes('settings.manage');
  const q = useQuery({ queryKey: ['settings'], queryFn: api.settings });

  const groups = new Map<string, Setting[]>();
  for (const s of q.data?.items ?? []) {
    const list = groups.get(s.category) ?? [];
    list.push(s);
    groups.set(s.category, list);
  }

  return (
    <Page title="Settings" actions={<ExportButtons report="settings" name="Settings" build={() => settingsReport()} />}>
      <p className="muted">Owner-managed exposure and configuration settings. Lists are under Masters. Financial rule changes require a separate approval process.</p>
      {owner && q.isSuccess && <ExposureEditor setting={q.data.items.find(s=>s.key==='manager.default_exposure_limit')}/> }
      {owner&&<><ConfigurationCatalogue/><ConfigurationProposals/><ConfigurationTemplates/></>}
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
