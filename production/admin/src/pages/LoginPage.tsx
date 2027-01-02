import { useState } from 'react';
import { authMode, useAuth } from '../auth/auth';

export function LoginPage() {
  const { state, signIn, signInWithPassword, signInWithToken, resolver, enrollment, startEnrollment, finishEnrollment, completeChallenge, cancelMfa } = useAuth();
  const [token, setToken] = useState('');
  const [username, setUsername] = useState('');
  const [password, setPassword] = useState('');
  const [otp, setOtp] = useState('');
  const [factor, setFactor] = useState('');
  const [busy, setBusy] = useState(false);
  const [localError, setLocalError] = useState('');
  const factors = resolver?.hints.filter(h => h.factorId === 'totp') ?? [];
  const selected = factors.find(h => h.uid === factor) ?? factors[0];
  const run = async (action: () => Promise<void>) => {
    setBusy(true); setLocalError('');
    try { await action(); } catch { setLocalError('Could not complete the sign-in action. Try again.'); } finally { setOtp(''); setBusy(false); }
  };
  const mfaRequired = state.status === 'signedOut' && state.mfaRequired;
  const error = state.status === 'signedOut' ? state.error : undefined;
  const notice = state.status === 'signedOut' ? state.notice : undefined;

  return (
    <main className="login">
      <div className="card login-card">
        <h1 className="page-title">Shehnat Admin</h1>
        <p className="muted">Sign in with your staff account to review applications and listings.</p>
        {error && (
          <div className="status status-danger" role="alert">
            <span className="status-word">Error</span> {error}
          </div>
        )}
        {notice && <div className="status status-success" role="status">{notice}</div>}
        {localError && <p role="alert">{localError}</p>}
        {resolver || enrollment || mfaRequired ? (
          <div>
            <h2>{resolver ? 'Verify authenticator' : 'Set up staff authenticator'}</h2>
            {enrollment && <p>Add a time-based account in your authenticator app using this setup key. Keep it private: <code>{enrollment.secretKey}</code></p>}
            {resolver && factors.length > 1 && <label className="field"><span className="label">Authenticator</span><select value={selected?.uid ?? ''} onChange={e => setFactor(e.target.value)}>{factors.map(h => <option key={h.uid} value={h.uid}>{h.displayName ?? 'Authenticator'}</option>)}</select></label>}
            {resolver && !selected && <p>No supported authenticator is enrolled. Contact your administrator.</p>}
            {(enrollment || selected) ? <form onSubmit={e => { e.preventDefault(); void run(() => enrollment ? finishEnrollment(otp) : completeChallenge(selected!.uid, otp)); }}>
              <label className="field"><span className="label">Authenticator code</span><input value={otp} onChange={e => setOtp(e.target.value)} inputMode="numeric" autoComplete="one-time-code" pattern="[0-9]{6}" maxLength={6} required /></label>
              <button type="submit" className="btn btn-primary btn-block" disabled={busy || !/^\d{6}$/.test(otp)}>Verify</button>
            </form> : !resolver && <button type="button" className="btn btn-primary btn-block" disabled={busy} onClick={() => void run(startEnrollment)}>Set up authenticator</button>}
            <button type="button" className="btn btn-secondary btn-block" disabled={busy} onClick={() => void run(cancelMfa)}>Cancel and sign in again</button>
          </div>
        ) : authMode === 'firebase' ? (
          <>
            <form
              className="login-form"
              onSubmit={(e) => {
                e.preventDefault();
                void run(async () => { await signInWithPassword(username, password); setPassword(''); });
              }}
            >
              <label className="field">
                <span className="label">Username</span>
                <input required autoComplete="username" autoCapitalize="none" spellCheck={false} value={username} onChange={(e) => setUsername(e.target.value)} />
              </label>
              <label className="field">
                <span className="label">Password</span>
                <input type="password" required autoComplete="current-password" value={password} onChange={(e) => setPassword(e.target.value)} />
              </label>
              <button type="submit" className="btn btn-primary btn-block" disabled={busy || !username.trim() || !password}>Sign in</button>
            </form>
            <p className="muted">or</p>
            <button type="button" className="btn btn-secondary btn-block" disabled={busy} onClick={() => void run(signIn)}>
              Sign in with Google
            </button>
          </>
        ) : (
          <form
            onSubmit={(e) => {
              e.preventDefault();
              if (token.trim()) void signInWithToken(token);
            }}
          >
            <div className="status status-warning">
              <span className="status-word">Development</span> Token sign-in. Never available in a production build.
            </div>
            <label className="field">
              <span className="label">Bearer token</span>
              <textarea rows={4} value={token} onChange={(e) => setToken(e.target.value)} autoComplete="off" />
            </label>
            <button type="submit" className="btn btn-primary btn-block" disabled={!token.trim()}>
              Use token
            </button>
          </form>
        )}
      </div>
    </main>
  );
}
