import { useState } from 'react';
import { authMode, useAuth } from '../auth/auth';

export function LoginPage() {
  const { state, signIn, signInWithToken } = useAuth();
  const [token, setToken] = useState('');
  const error = state.status === 'signedOut' ? state.error : undefined;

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
        {authMode === 'firebase' ? (
          <button type="button" className="btn btn-primary btn-block" onClick={() => void signIn()}>
            Sign in with Google
          </button>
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
