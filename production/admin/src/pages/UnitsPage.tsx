import { useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { api, type Unit } from '../api/endpoints';
import { useMe } from '../auth/auth';
import { Card, Empty, ErrorNote, Loading, Page } from '../components/ui';
import { emptyUnit, unitProblem, validReason } from '../lib/masterPolicy';

function Units() {
  const client = useQueryClient();
  const [editing, setEditing] = useState<Unit | null>(null);
  const [draft, setDraft] = useState(emptyUnit);
  const [reason, setReason] = useState('');
  const list = useQuery({ queryKey: ['units'], queryFn: api.units, retry: false });

  const reset = (row: Unit | null = null) => {
    setEditing(row);
    setDraft(row ? { code: row.code, name: row.name, active: row.is_active } : emptyUnit);
    setReason('');
    save.reset();
  };
  const current = editing ? list.data?.items.find((u) => u.id === editing.id) : undefined;
  const stale = !!current && current.version !== editing?.version;
  const problem = unitProblem(draft);
  const ready = !problem && validReason(reason) && !stale;
  const save = useMutation({
    mutationFn: () =>
      api.saveUnit({
        code: draft.code,
        name: draft.name.trim(),
        active: draft.active,
        ...(editing ? { id: editing.id, version: editing.version } : {}),
        reason: reason.trim(),
      }),
    onSuccess: () => {
      setEditing(null);
      setDraft(emptyUnit);
      setReason('');
    },
    onSettled: () => client.invalidateQueries({ queryKey: ['units'] }),
  });

  return (
    <>
      <Card title="Units of measurement">
        {list.isPending ? (
          <Loading />
        ) : list.error ? (
          <ErrorNote error={list.error} />
        ) : list.data.items.length ? (
          <div className="table-wrap">
            <table className="table">
              <thead>
                <tr>
                  <th scope="col">Unit</th>
                  <th scope="col">Code</th>
                  <th scope="col">Status</th>
                  <th scope="col">Action</th>
                </tr>
              </thead>
              <tbody>
                {list.data.items.map((u) => (
                  <tr key={u.id}>
                    <td>{u.name}</td>
                    <td>{u.code}</td>
                    <td>{u.is_active ? 'Active' : 'Inactive'}</td>
                    <td>
                      <button type="button" className="btn btn-secondary btn-sm" disabled={save.isPending} onClick={() => reset(u)}>
                        Edit
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        ) : (
          <Empty>No units yet.</Empty>
        )}
      </Card>
      <Card title={editing ? `Edit ${editing.name}` : 'Add unit'}>
        <form
          onSubmit={(e) => {
            e.preventDefault();
            if (ready && !save.isPending) save.mutate();
          }}
        >
          {stale && <p role="alert">This unit changed. Cancel and select it again before saving.</p>}
          <fieldset disabled={save.isPending}>
            <label className="field">
              <span className="label">Code (cannot change after creation)</span>
              <input value={draft.code} maxLength={30} disabled={!!editing} onChange={(e) => setDraft({ ...draft, code: e.target.value })} />
            </label>
            <label className="field">
              <span className="label">Name as shown on products (for example bag, carton, kg)</span>
              <input value={draft.name} maxLength={40} onChange={(e) => setDraft({ ...draft, name: e.target.value })} />
            </label>
            <label className="checkbox">
              <input type="checkbox" checked={draft.active} onChange={(e) => setDraft({ ...draft, active: e.target.checked })} />
              Active
            </label>
            <label className="field">
              <span className="label">Audit reason (required)</span>
              <textarea value={reason} maxLength={1000} onChange={(e) => setReason(e.target.value)} />
            </label>
            {problem && (draft.code || draft.name) && <p className="muted">{problem}</p>}
            <button type="submit" className="btn btn-primary" disabled={!ready || save.isPending}>Save unit</button>{' '}
            <button type="button" className="btn btn-secondary" onClick={() => reset()}>Clear / cancel</button>
          </fieldset>
        </form>
        {save.error && <ErrorNote error={save.error} />}
      </Card>
    </>
  );
}

// The server also requires the owner for every unit read and save.
export function UnitsPage() {
  const me = useMe();
  const owner = me.canReopenRegistrations === true && me.permissions.includes('settings.manage');
  return <Page title="Units">{owner ? <Units /> : <Empty>Owner access required.</Empty>}</Page>;
}
