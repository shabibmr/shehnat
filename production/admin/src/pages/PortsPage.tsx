import { useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { api, type Port } from '../api/endpoints';
import { useMe } from '../auth/auth';
import { Card, Empty, ErrorNote, Loading, Page } from '../components/ui';
import { emptyPort, portProblem, validReason } from '../lib/masterPolicy';

function Ports() {
  const client = useQueryClient();
  const [editing, setEditing] = useState<Port | null>(null);
  const [draft, setDraft] = useState(emptyPort);
  const [reason, setReason] = useState('');
  const list = useQuery({ queryKey: ['ports'], queryFn: api.ports, retry: false });
  const countries = useQuery({ queryKey: ['meta', 'countries'], queryFn: api.countries });
  const countryName = (id: string) => countries.data?.items.find((c) => c.id === id)?.name ?? id;

  const reset = (row: Port | null = null) => {
    setEditing(row);
    setDraft(row ? { code: row.code, name: row.name, countryId: row.country_id, active: row.is_active } : emptyPort);
    setReason('');
    save.reset();
  };
  const current = editing ? list.data?.items.find((p) => p.id === editing.id) : undefined;
  const stale = !!current && current.version !== editing?.version;
  const problem = portProblem(draft);
  const ready = !problem && validReason(reason) && !stale;
  const save = useMutation({
    mutationFn: () =>
      api.savePort({
        code: draft.code,
        name: draft.name.trim(),
        countryId: draft.countryId,
        active: draft.active,
        ...(editing ? { id: editing.id, version: editing.version } : {}),
        reason: reason.trim(),
      }),
    onSuccess: () => {
      setEditing(null);
      setDraft(emptyPort);
      setReason('');
    },
    onSettled: () => client.invalidateQueries({ queryKey: ['ports'] }),
  });

  return (
    <>
      <Card title="Ports">
        {list.isPending ? (
          <Loading />
        ) : list.error ? (
          <ErrorNote error={list.error} />
        ) : list.data.items.length ? (
          <div className="table-wrap">
            <table className="table">
              <thead>
                <tr>
                  <th scope="col">Port</th>
                  <th scope="col">Code</th>
                  <th scope="col">Country</th>
                  <th scope="col">Status</th>
                  <th scope="col">Action</th>
                </tr>
              </thead>
              <tbody>
                {list.data.items.map((p) => (
                  <tr key={p.id}>
                    <td>{p.name}</td>
                    <td>{p.code}</td>
                    <td>{countryName(p.country_id)}</td>
                    <td>{p.is_active ? 'Active' : 'Inactive'}</td>
                    <td>
                      <button type="button" className="btn btn-secondary btn-sm" disabled={save.isPending} onClick={() => reset(p)}>
                        Edit
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        ) : (
          <Empty>No ports yet.</Empty>
        )}
      </Card>
      <Card title={editing ? `Edit ${editing.name}` : 'Add port'}>
        <form
          onSubmit={(e) => {
            e.preventDefault();
            if (ready && !save.isPending) save.mutate();
          }}
        >
          {stale && <p role="alert">This port changed. Cancel and select it again before saving.</p>}
          <fieldset disabled={save.isPending}>
            <label className="field">
              <span className="label">UN/LOCODE, for example INMUN (cannot change after creation)</span>
              <input value={draft.code} maxLength={5} disabled={!!editing} onChange={(e) => setDraft({ ...draft, code: e.target.value.toUpperCase() })} />
            </label>
            <label className="field">
              <span className="label">Name</span>
              <input value={draft.name} maxLength={100} onChange={(e) => setDraft({ ...draft, name: e.target.value })} />
            </label>
            <label className="field">
              <span className="label">Country (cannot change after creation)</span>
              <select value={draft.countryId} disabled={!!editing} onChange={(e) => setDraft({ ...draft, countryId: e.target.value })}>
                <option value="">Select country</option>
                {countries.data?.items.map((c) => (
                  <option key={c.id} value={c.id}>{c.name}</option>
                ))}
              </select>
            </label>
            {countries.error && <ErrorNote error={countries.error} />}
            <label className="checkbox">
              <input type="checkbox" checked={draft.active} onChange={(e) => setDraft({ ...draft, active: e.target.checked })} />
              Active
            </label>
            <label className="field">
              <span className="label">Audit reason (required)</span>
              <textarea value={reason} maxLength={1000} onChange={(e) => setReason(e.target.value)} />
            </label>
            {problem && (draft.code || draft.name) && <p className="muted">{problem}</p>}
            <button type="submit" className="btn btn-primary" disabled={!ready || save.isPending}>Save port</button>{' '}
            <button type="button" className="btn btn-secondary" onClick={() => reset()}>Clear / cancel</button>
          </fieldset>
        </form>
        {save.error && <ErrorNote error={save.error} />}
      </Card>
    </>
  );
}

// The server also requires the owner for every port read and save.
export function PortsPage() {
  const me = useMe();
  const owner = me.canReopenRegistrations === true && me.permissions.includes('settings.manage');
  return <Page title="Ports">{owner ? <Ports /> : <Empty>Owner access required.</Empty>}</Page>;
}
