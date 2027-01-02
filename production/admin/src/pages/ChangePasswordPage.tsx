import { useState } from 'react';
import { useAuth } from '../auth/auth';
import { passwordChangeError, validNewPassword } from '../auth/passwords';
import { NewPasswordField } from '../components/NewPasswordField';
import { Card, Page } from '../components/ui';

// Firebase changes the password directly. The API never sees it, and it is not in the audit log.
export function ChangePasswordPage() {
  const { changePassword, hasAuthenticator } = useAuth();
  const [current, setCurrent] = useState('');
  const [next, setNext] = useState('');
  const [code, setCode] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const needsCode = hasAuthenticator();
  const ready = current !== '' && validNewPassword(next) && next !== current && (!needsCode || /^\d{6}$/.test(code));
  const save = async () => {
    setBusy(true);
    setError('');
    // Success signs this session out, which replaces this page with the sign-in screen.
    try { await changePassword(current, next, code); } catch (e) { setError(passwordChangeError(e)); setCode(''); setBusy(false); }
  };
  return (
    <Page title="Change my password">
      <p className="muted">You will be signed out here now, and on other devices within 15 minutes. Then sign in with the new password.</p>
      <Card>
        <form className="card-form" onSubmit={(e) => { e.preventDefault(); if (ready && !busy) void save(); }}>
          <label className="field">
            <span className="label">Current password</span>
            <input type="password" required autoComplete="current-password" value={current} disabled={busy} onChange={(e) => setCurrent(e.target.value)} />
          </label>
          <NewPasswordField label="New password" value={next} disabled={busy} onChange={setNext} />
          {needsCode && (
            <label className="field">
              <span className="label">Authenticator code</span>
              <input value={code} required inputMode="numeric" autoComplete="one-time-code" pattern="[0-9]{6}" maxLength={6} disabled={busy} onChange={(e) => setCode(e.target.value)} />
            </label>
          )}
          {next !== '' && next === current && <p role="alert" className="error-text">Choose a password different from the current one.</p>}
          {error && <p role="alert" className="error-text">{error}</p>}
          <button type="submit" className="btn btn-primary" disabled={!ready || busy}>{busy ? 'Changing…' : 'Change password'}</button>
        </form>
      </Card>
    </Page>
  );
}
