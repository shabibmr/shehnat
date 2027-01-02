import { useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { Link } from 'react-router';
import { createStaff, staffRoleList, type NewStaff } from '../api/staffIdentity';
import { useMe } from '../auth/auth';
import { validNewPassword, validUsername } from '../auth/passwords';
import { NewPasswordField } from '../components/NewPasswordField';
import { Card, Empty, ErrorNote, Loading, Page } from '../components/ui';
import { roleLabel } from '../lib/roles';
import { useAdmin } from './SectionPage';

const empty = { name: '', username: '', password: '', role: '', reason: '' };

export function StaffCreatePage() {
  const { pending, ownerRole } = useAdmin();
  const qc = useQueryClient();
  const me = useMe();
  const allowed = ownerRole || me.permissions.includes('staff.manage');
  const roles = useQuery({ queryKey: ['staff-roles', me.id], queryFn: staffRoleList, enabled: allowed, retry: false });
  // The server says which roles this person may give.
  const choices = roles.data?.filter((r) => r.canAssign) ?? [];
  const [form, setForm] = useState(empty);
  const [created, setCreated] = useState('');
  const create = useMutation({
    mutationFn: (staff: NewStaff) => createStaff(staff),
    onSuccess: async (_, staff) => {
      setCreated(staff.username);
      setForm(empty);
      await qc.invalidateQueries({ queryKey: ['staff-directory'] });
    },
  });
  if (pending) return <Page title="Create staff"><Loading /></Page>;
  if (!allowed) return <Page title="Create staff"><Empty>You need Manage staff access.</Empty></Page>;
  const { role } = form;
  const username = form.username.trim();
  const badUsername = username !== '' && !validUsername(username);
  const staff: NewStaff | null = role && validUsername(username) && validNewPassword(form.password) && form.name.trim() && form.reason.trim()
    ? { username, password: form.password, name: form.name.trim(), role, reason: form.reason.trim() }
    : null;
  return (
    <Page title="Create staff">
      <p className="muted">They can sign in to Admin at once with this username and password. Nothing is emailed, so give them both yourself.</p>
      {!ownerRole && <p className="muted">You can give only roles within your own access. The owner creates staff who approve or handle bank, Treasury or Shipment work.</p>}
      {created && (
        <div className="status status-success" role="status">
          <span className="status-word">Created</span> <bdi>{created}</bdi> can sign in now. <Link to="/staff-directory">Open the staff directory</Link>
        </div>
      )}
      <Card>
        <form
          className="card-form"
          autoComplete="off"
          onSubmit={(e) => {
            e.preventDefault();
            if (!staff || create.isPending) return;
            setCreated('');
            create.mutate(staff);
          }}
        >
          <div className="grid-2">
            <label className="field">
              <span className="label">Full name</span>
              <input required maxLength={200} value={form.name} onChange={(e) => setForm({ ...form, name: e.target.value })} />
            </label>
            <label className="field">
              <span className="label">Role</span>
              <select required value={role} onChange={(e) => setForm({ ...form, role: e.target.value })}>
                <option value="">Select</option>
                {choices.map((r) => <option key={r.code} value={r.code}>{roleLabel(r)}</option>)}
              </select>
            </label>
            <div>
              <label className="field">
                <span className="label">Username</span>
                <input required maxLength={30} autoCapitalize="none" spellCheck={false} placeholder="ahmed.ops" aria-describedby="username-rule" aria-invalid={badUsername} value={form.username} onChange={(e) => setForm({ ...form, username: e.target.value.toLowerCase() })} />
              </label>
              <p id="username-rule" className={badUsername ? 'error-text' : 'muted'}>3 to 30 characters, starting with a letter. Use small letters and numbers, with single dots, hyphens or underscores between them. It cannot be changed later.</p>
            </div>
            <NewPasswordField label="Password" value={form.password} disabled={create.isPending} onChange={(password) => setForm({ ...form, password })} />
          </div>
          <label className="field">
            <span className="label">Audit reason (required)</span>
            <textarea required maxLength={1000} value={form.reason} onChange={(e) => setForm({ ...form, reason: e.target.value })} />
          </label>
          {roles.error && <ErrorNote error={roles.error} />}
          {create.error && <ErrorNote error={create.error} />}
          <button type="submit" className="btn btn-primary" disabled={!staff || create.isPending}>{create.isPending ? 'Creating…' : 'Create staff'}</button>
        </form>
      </Card>
    </Page>
  );
}
