import { useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { createRole, saveRole, staffRoleList, type Role } from '../api/staffIdentity';
import { useMe } from '../auth/auth';
import { Card, Empty, ErrorNote, Loading, Page, Status } from '../components/ui';
import { permissionLabel, roleLabel, tickBlocked, ticks, toggleTick, type Tick } from '../lib/roles';
import { useAdmin } from './SectionPage';
import '../styles/staff-identity.css';

const empty = { name: '', permissions: [] as Tick[], active: true, reason: '' };

export function RolesPage() {
  const me = useMe();
  const qc = useQueryClient();
  const { pending, ownerRole } = useAdmin();
  const allowed = ownerRole || me.permissions.includes('staff.manage');
  // A staff manager can only tick what they hold; the server refuses anything else.
  const offered = ticks.filter((t) => ownerRole || me.permissions.includes(t.code));
  const q = useQuery({ queryKey: ['staff-roles', me.id], queryFn: staffRoleList, enabled: allowed, retry: false });
  const [editing, setEditing] = useState<Role | null>(null);
  const [form, setForm] = useState(empty);
  const [done, setDone] = useState('');
  const stale = !!editing && q.data?.find((r) => r.id === editing.id)?.version !== editing.version;
  const name = form.name.trim();
  const reason = form.reason.trim();
  const valid = !stale && name !== '' && form.permissions.length > 0 && reason !== '';
  const start = (role: Role | null) => {
    setEditing(role);
    setForm(role ? { ...empty, name: role.name, active: role.active, permissions: ticks.filter((t) => role.permissions.includes(t.code)).map((t) => t.code) } : empty);
    setDone('');
  };
  const save = useMutation({
    mutationFn: () => (editing ? saveRole(editing, { name, permissions: form.permissions, active: form.active, reason }) : createRole({ name, permissions: form.permissions, reason })),
    onMutate: () => setDone(''),
    onSuccess: () => {
      setDone(`Saved ${name}.`);
      setEditing(null);
      setForm(empty);
    },
    onSettled: () => qc.invalidateQueries({ queryKey: ['staff-roles', me.id] }),
  });
  if (pending) return <Page title="Roles"><Loading /></Page>;
  if (!allowed) return <Page title="Roles"><Empty>You need Manage staff access.</Empty></Page>;
  return (
    <Page title="Roles">
      <p className="muted">A role is a set of ticks, and a person may hold several. Built-in roles cannot be changed; make a new role to vary one. A change applies from the person’s next request.</p>
      <p className="muted">
        {ownerRole
          ? 'Manage staff lets someone run staff accounts and roles within their own access. It cannot be combined with approving, bank, Treasury or Shipment access.'
          : 'You can make and change roles that hold only ticks you have. Roles you hold, and roles used by people with wider access than yours, are for the owner.'}
      </p>
      {q.isPending ? <Loading /> : q.error ? <ErrorNote error={q.error} /> : (
        <Card title="Staff roles">
          <div className="table-wrap">
            <table className="table">
              <thead><tr><th scope="col">Role</th><th scope="col">Type</th><th scope="col">Can do</th><th scope="col">Staff</th><th scope="col">Status</th><th scope="col">Actions</th></tr></thead>
              <tbody>
                {q.data.map((role) => (
                  <tr key={role.id}>
                    <td>{roleLabel(role)}</td>
                    <td>{role.system ? 'Built-in' : 'Custom'}</td>
                    <td className="staff-wrap">{role.permissions.length ? role.permissions.map(permissionLabel).join(', ') : 'Nothing to tick'}</td>
                    <td>{role.holders}</td>
                    <td><Status value={role.active ? 'active' : 'inactive'} /></td>
                    <td>{!role.canEdit ? '—' : <button type="button" className="btn btn-secondary btn-sm" disabled={save.isPending} onClick={() => start(role)}>Edit</button>}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </Card>
      )}
      {done && <div className="status status-success" role="status">{done}</div>}
      <Card title={editing ? `Edit ${editing.name}` : 'New role'}>
        <form
          className="card-form"
          autoComplete="off"
          onSubmit={(e) => {
            e.preventDefault();
            if (valid && !save.isPending) save.mutate();
          }}
        >
          {stale && <p role="alert">Record changed. Select its latest version.</p>}
          <label className="field">
            <span className="label">Role name</span>
            <input required maxLength={100} value={form.name} onChange={(e) => setForm({ ...form, name: e.target.value })} />
          </label>
          <fieldset>
            <legend>Can do</legend>
            {offered.map((t) => (
              <label className="checkbox" key={t.code}>
                <input type="checkbox" checked={form.permissions.includes(t.code)} disabled={!form.permissions.includes(t.code) && tickBlocked(form.permissions, t.code)} onChange={(e) => setForm({ ...form, permissions: toggleTick(form.permissions, t.code, e.target.checked) })} />
                {t.label}
              </label>
            ))}
          </fieldset>
          {editing && (
            <label className="checkbox">
              <input type="checkbox" checked={form.active} onChange={(e) => setForm({ ...form, active: e.target.checked })} />
              Role is active
            </label>
          )}
          <label className="field">
            <span className="label">Audit reason (required)</span>
            <textarea required maxLength={1000} value={form.reason} onChange={(e) => setForm({ ...form, reason: e.target.value })} />
          </label>
          {save.error && <ErrorNote error={save.error} />}
          <div className="staff-actions">
            <button type="submit" className="btn btn-primary" disabled={!valid || save.isPending}>{editing ? 'Save role' : 'Create role'}</button>
            {editing && <button type="button" className="btn btn-secondary" disabled={save.isPending} onClick={() => start(null)}>Cancel</button>}
          </div>
        </form>
      </Card>
    </Page>
  );
}
