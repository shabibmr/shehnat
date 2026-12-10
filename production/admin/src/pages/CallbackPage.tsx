import { useEffect, useRef, useState } from 'react';
import { useNavigate } from 'react-router';
import { useAuth, userManager } from '../auth/auth';
import { safeReturnTo } from '../lib/returnTo';

// Completes the OIDC authorization-code redirect, then returns to the page the
// reviewer was on when they signed in.
export function CallbackPage() {
  const navigate = useNavigate();
  const { refresh } = useAuth();
  const [error, setError] = useState<string | null>(null);
  const started = useRef(false);

  useEffect(() => {
    if (started.current) return; // React StrictMode runs effects twice in dev
    started.current = true;
    userManager()
      .signinRedirectCallback()
      .then(async (user) => {
        await refresh();
        const state = user.state as { returnTo?: unknown } | undefined;
        navigate(safeReturnTo(state?.returnTo), { replace: true });
      })
      .catch((e: Error) => setError(e.message));
  }, [navigate, refresh]);

  return (
    <main className="login">
      <div className="card login-card">
        {error ? (
          <div className="status status-danger" role="alert">
            <span className="status-word">Error</span> Sign-in could not be completed: {error}
          </div>
        ) : (
          <p className="muted" role="status">
            Signing you in…
          </p>
        )}
      </div>
    </main>
  );
}
