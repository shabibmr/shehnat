import { useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { api, type Currency } from '../api/endpoints';
import { useMe } from '../auth/auth';
import { Card, Empty, ErrorNote, Loading, Page } from '../components/ui';
import { emptyCurrency, currencyProblem, validReason } from '../lib/masterPolicy';

function Currencies() {
  const client = useQueryClient();
  const [editing, setEditing] = useState<Currency | null>(null);
  const [draft, setDraft] = useState(emptyCurrency);
  const [reason, setReason] = useState('');
  const list = useQuery({ queryKey: ['currencies'], queryFn: api.currencies, retry: false });

  const reset = (row: Currency | null = null) => {
    setEditing(row);
    setDraft(row ? { code: row.code, name: row.name, symbol: row.symbol ?? '', minorUnits: String(row.minor_units), active: row.is_active } : emptyCurrency);
    setReason('');
    save.reset();
  };
  const current = editing ? list.data?.items.find((r) => r.id === editing.id) : undefined;
  const stale = !!current && current.version !== editing?.version;
  const problem = currencyProblem(draft);
  const ready = !problem && validReason(reason) && !stale;
  const save = useMutation({
    mutationFn: () =>
      api.saveCurrency({
        code: draft.code,
        name: draft.name.trim(),
        ...(draft.symbol.trim() ? { symbol: draft.symbol.trim() } : {}),
        minorUnits: Number(draft.minorUnits),
        active: draft.active,
        ...(editing ? { id: editing.id, version: editing.version } : {}),
        reason: reason.trim(),
      }),
    onSuccess: () => {
      setEditing(null);
      setDraft(emptyCurrency);
      setReason('');
    },
    onSettled: () => client.invalidateQueries({ queryKey: ['currencies'] }),
  });

  return (
    <>
      <Card title="Currencies">
        {list.isPending ? (
          <Loading />
        ) : list.error ? (
          <ErrorNote error={list.error} />
        ) : list.data.items.length ? (
          <div className="table-wrap">
            <table className="table">
              <thead>
                <tr>
                  <th scope="col">Currency</th>
                  <th scope="col">Code</th>
                  <th scope="col">Symbol</th>
                  <th scope="col">Decimal places</th>
                  <th scope="col">Status</th>
                  <th scope="col">Action</th>
                </tr>
              </thead>
              <tbody>
                {list.data.items.map((r) => (
                  <tr key={r.id}>
                    <td>{r.name}</td>
                    <td>{r.code}</td>
                    <td>{r.symbol ?? ''}</td>
                    <td>{r.minor_units}</td>
                    <td>{r.is_active ? 'Active' : 'Inactive'}</td>
                    <td>
                      <button type="button" className="btn btn-secondary btn-sm" disabled={save.isPending} onClick={() => reset(r)}>
                        Edit
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        ) : (
          <Empty>No currencies yet.</Empty>
        )}
      </Card>
      <Card title={editing ? `Edit ${editing.name}` : 'Add currency'}>
        <form
          onSubmit={(e) => {
            e.preventDefault();
            if (ready && !save.isPending) save.mutate();
          }}
        >
          {stale && <p role="alert">This currency changed. Cancel and select it again before saving.</p>}
          <fieldset disabled={save.isPending}>
            <p className="muted">A reference list only. All amounts in Shehnat are US dollars; USD cannot be deactivated.</p>
            <label className="field">
              <span className="label">ISO 4217 code (cannot change after creation)</span>
              <input value={draft.code} maxLength={3} disabled={!!editing} onChange={(e) => setDraft({ ...draft, code: e.target.value.toUpperCase() })} />
            </label>
            <label className="field">
              <span className="label">Name</span>
              <input value={draft.name} maxLength={100} onChange={(e) => setDraft({ ...draft, name: e.target.value })} />
            </label>
            <label className="field">
              <span className="label">Symbol (optional)</span>
              <input value={draft.symbol} maxLength={8} onChange={(e) => setDraft({ ...draft, symbol: e.target.value })} />
            </label>
            <label className="field">
              <span className="label">Decimal places</span>
              <input value={draft.minorUnits} maxLength={1} disabled={editing?.code === 'USD'} onChange={(e) => setDraft({ ...draft, minorUnits: e.target.value })} />
            </label>
            <label className="checkbox">
              <input type="checkbox" checked={draft.active} disabled={editing?.code === 'USD'} onChange={(e) => setDraft({ ...draft, active: e.target.checked })} />
              Active
            </label>
            <label className="field">
              <span className="label">Audit reason (required)</span>
              <textarea value={reason} maxLength={1000} onChange={(e) => setReason(e.target.value)} />
            </label>
            {problem && (draft.code || draft.name) && <p className="muted">{problem}</p>}
            <button type="submit" className="btn btn-primary" disabled={!ready || save.isPending}>Save currency</button>{' '}
            <button type="button" className="btn btn-secondary" onClick={() => reset()}>Clear / cancel</button>
          </fieldset>
        </form>
        {save.error && <ErrorNote error={save.error} />}
      </Card>
    </>
  );
}

// The server also requires the owner for every currency read and save.
export function CurrenciesPage() {
  const me = useMe();
  const owner = me.canReopenRegistrations === true && me.permissions.includes('settings.manage');
  return <Page title="Currencies">{owner ? <Currencies /> : <Empty>Owner access required.</Empty>}</Page>;
}
