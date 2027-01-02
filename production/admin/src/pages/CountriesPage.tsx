import { useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { api, type CountryMaster } from '../api/endpoints';
import { useMe } from '../auth/auth';
import { Card, Empty, ErrorNote, Loading, Page } from '../components/ui';
import { humanize } from '../lib/format';
import { emptyCountry, countryProblem, validReason } from '../lib/masterPolicy';

function Countries() {
  const client = useQueryClient();
  const [editing, setEditing] = useState<CountryMaster | null>(null);
  const [draft, setDraft] = useState(emptyCountry);
  const [reason, setReason] = useState('');
  const list = useQuery({ queryKey: ['countryMasters'], queryFn: api.countryMasters, retry: false });

  const reset = (row: CountryMaster | null = null) => {
    setEditing(row);
    setDraft(row ? { iso2: row.iso2, iso3: row.iso3, name: row.name, phoneCode: row.phone_code ?? '', active: row.is_active } : emptyCountry);
    setReason('');
    save.reset();
  };
  const current = editing ? list.data?.items.find((r) => r.id === editing.id) : undefined;
  const stale = !!current && current.version !== editing?.version;
  const problem = countryProblem(draft);
  const ready = !problem && validReason(reason) && !stale;
  const save = useMutation({
    mutationFn: () =>
      api.saveCountry({
        iso2: draft.iso2,
        iso3: draft.iso3,
        name: draft.name.trim(),
        ...(draft.phoneCode.trim() ? { phoneCode: draft.phoneCode.trim() } : {}),
        active: draft.active,
        ...(editing ? { id: editing.id, version: editing.version } : {}),
        reason: reason.trim(),
      }),
    onSuccess: () => {
      setEditing(null);
      setDraft(emptyCountry);
      setReason('');
    },
    onSettled: () => Promise.all([client.invalidateQueries({ queryKey: ['countryMasters'] }), client.invalidateQueries({ queryKey: ['meta', 'countries'] })]),
  });

  return (
    <>
      <Card title="Countries">
        {list.isPending ? (
          <Loading />
        ) : list.error ? (
          <ErrorNote error={list.error} />
        ) : list.data.items.length ? (
          <div className="table-wrap">
            <table className="table">
              <thead>
                <tr>
                  <th scope="col">Country</th>
                  <th scope="col">Codes</th>
                  <th scope="col">Phone code</th>
                  <th scope="col">Restrictions in force</th>
                  <th scope="col">Status</th>
                  <th scope="col">Action</th>
                </tr>
              </thead>
              <tbody>
                {list.data.items.map((r) => (
                  <tr key={r.id}>
                    <td>{r.name}</td>
                    <td>{r.iso2} / {r.iso3}</td>
                    <td>{r.phone_code ?? ''}</td>
                    <td>{r.restrictions.map(humanize).join(', ') || 'None'}</td>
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
          <Empty>No countries yet.</Empty>
        )}
      </Card>
      <Card title={editing ? `Edit ${editing.name}` : 'Add country'}>
        <form
          onSubmit={(e) => {
            e.preventDefault();
            if (ready && !save.isPending) save.mutate();
          }}
        >
          {stale && <p role="alert">This country changed. Cancel and select it again before saving.</p>}
          <fieldset disabled={save.isPending}>
            <label className="field">
              <span className="label">Two-letter ISO code (cannot change after creation)</span>
              <input value={draft.iso2} maxLength={2} disabled={!!editing} onChange={(e) => setDraft({ ...draft, iso2: e.target.value.toUpperCase() })} />
            </label>
            <label className="field">
              <span className="label">Three-letter ISO code (cannot change after creation)</span>
              <input value={draft.iso3} maxLength={3} disabled={!!editing} onChange={(e) => setDraft({ ...draft, iso3: e.target.value.toUpperCase() })} />
            </label>
            <label className="field">
              <span className="label">Name</span>
              <input value={draft.name} maxLength={150} onChange={(e) => setDraft({ ...draft, name: e.target.value })} />
            </label>
            <label className="field">
              <span className="label">Phone code (optional)</span>
              <input value={draft.phoneCode} maxLength={10} onChange={(e) => setDraft({ ...draft, phoneCode: e.target.value })} />
            </label>
            <p className="muted">Deactivating stops new use; saved records keep the country. To block a country, add a restriction on the Masters page.</p>
            <label className="checkbox">
              <input type="checkbox" checked={draft.active} onChange={(e) => setDraft({ ...draft, active: e.target.checked })} />
              Active
            </label>
            <label className="field">
              <span className="label">Audit reason (required)</span>
              <textarea value={reason} maxLength={1000} onChange={(e) => setReason(e.target.value)} />
            </label>
            {problem && (draft.iso2 || draft.name) && <p className="muted">{problem}</p>}
            <button type="submit" className="btn btn-primary" disabled={!ready || save.isPending}>Save country</button>{' '}
            <button type="button" className="btn btn-secondary" onClick={() => reset()}>Clear / cancel</button>
          </fieldset>
        </form>
        {save.error && <ErrorNote error={save.error} />}
      </Card>
    </>
  );
}

// The server also requires the owner for every country read and save.
export function CountriesPage() {
  const me = useMe();
  const owner = me.canReopenRegistrations === true && me.permissions.includes('settings.manage');
  return <Page title="Countries">{owner ? <Countries /> : <Empty>Owner access required.</Empty>}</Page>;
}
