// Staff sign-in. Two modes:
//  - "oidc": authorization code + PKCE via oidc-client-ts. The provider is not
//    chosen yet; configure it with the VITE_OIDC_* variables.
//  - "dev": paste a bearer token by hand. Only honoured by the Vite dev server
//    (import.meta.env.DEV), so a production build can never enable it.
// The backend rejects tokens issued more than 15 minutes ago, so OIDC uses
// silent renew to keep the access token fresh.
import { createContext, useCallback, useContext, useEffect, useMemo, useState, type ReactNode } from 'react';
import { UserManager, WebStorageStateStore } from 'oidc-client-ts';
import { ApiError, setTokenProvider, setUnauthorizedHandler } from '../api/client';
import { api, type Me } from '../api/endpoints';
import { clearAllDrafts } from '../lib/draft';
import { safeReturnTo } from '../lib/returnTo';

export const authMode: 'oidc' | 'dev' =
  import.meta.env.DEV && import.meta.env.VITE_AUTH_MODE === 'dev' ? 'dev' : 'oidc';

const DEV_TOKEN_KEY = 'shehnat.admin.devToken';

let manager: UserManager | null = null;
export function userManager(): UserManager {
  if (manager) return manager;
  const authority = import.meta.env.VITE_OIDC_AUTHORITY;
  const clientId = import.meta.env.VITE_OIDC_CLIENT_ID;
  if (!authority || !clientId) {
    throw new Error('Sign-in is not configured: set VITE_OIDC_AUTHORITY and VITE_OIDC_CLIENT_ID.');
  }
  const audience = import.meta.env.VITE_OIDC_AUDIENCE;
  manager = new UserManager({
    authority,
    client_id: clientId,
    redirect_uri: `${window.location.origin}/callback`,
    post_logout_redirect_uri: `${window.location.origin}/`,
    response_type: 'code',
    scope: import.meta.env.VITE_OIDC_SCOPE || 'openid profile email',
    automaticSilentRenew: true,
    userStore: new WebStorageStateStore({ store: window.sessionStorage }),
    extraQueryParams: audience ? { audience } : undefined,
  });
  return manager;
}

async function currentToken(): Promise<string | null> {
  if (authMode === 'dev') return sessionStorage.getItem(DEV_TOKEN_KEY);
  const user = await userManager().getUser();
  return user && !user.expired ? user.access_token : null;
}
setTokenProvider(currentToken);

type AuthState =
  | { status: 'loading' }
  | { status: 'signedOut'; error?: string }
  | { status: 'signedIn'; me: Me };

interface AuthApi {
  state: AuthState;
  signIn: () => Promise<void>;
  signInWithToken: (token: string) => Promise<void>;
  signOut: () => Promise<void>;
  refresh: () => Promise<void>;
}

const AuthContext = createContext<AuthApi | null>(null);

export function AuthProvider({ children }: { children: ReactNode }) {
  const [state, setState] = useState<AuthState>({ status: 'loading' });

  const refresh = useCallback(async () => {
    let token: string | null;
    try {
      token = await currentToken();
    } catch (e) {
      setState({ status: 'signedOut', error: (e as Error).message });
      return;
    }
    if (!token) {
      setState({ status: 'signedOut' });
      return;
    }
    try {
      const me = await api.me();
      if (me.accountType !== 'staff') {
        setState({ status: 'signedOut', error: 'This account is not a staff account.' });
        return;
      }
      setState({ status: 'signedIn', me });
    } catch (e) {
      const msg =
        e instanceof ApiError && e.status === 403
          ? 'This account is not active on Shehnat.'
          : e instanceof ApiError && e.status === 401
            ? 'Your session has ended. Sign in again.'
            : 'The server could not be reached.';
      setState({ status: 'signedOut', error: msg });
    }
  }, []);

  // A 401 mid-review shows the sign-in screen in place; the URL and any
  // drafts are kept, so the reviewer returns to the same page.
  useEffect(() => {
    setUnauthorizedHandler(() =>
      setState((s) => (s.status === 'signedIn' ? { status: 'signedOut', error: 'Your session has ended. Sign in again; what you typed is kept.' } : s)),
    );
    return () => setUnauthorizedHandler(() => {});
  }, []);

  useEffect(() => {
    void refresh();
    if (authMode !== 'oidc') return;
    let um: UserManager;
    try {
      um = userManager();
    } catch {
      return;
    }
    const onSignedOut = () => setState({ status: 'signedOut', error: 'Your session has ended. Sign in again.' });
    um.events.addUserSignedOut(onSignedOut);
    um.events.addSilentRenewError(onSignedOut);
    return () => {
      um.events.removeUserSignedOut(onSignedOut);
      um.events.removeSilentRenewError(onSignedOut);
    };
  }, [refresh]);

  const value = useMemo<AuthApi>(
    () => ({
      state,
      refresh,
      signIn: async () => {
        try {
          const here = window.location.pathname + window.location.search;
          await userManager().signinRedirect({ state: { returnTo: safeReturnTo(here) } });
        } catch (e) {
          setState({ status: 'signedOut', error: (e as Error).message });
        }
      },
      signInWithToken: async (token: string) => {
        sessionStorage.setItem(DEV_TOKEN_KEY, token.trim());
        setState({ status: 'loading' });
        await refresh();
      },
      signOut: async () => {
        clearAllDrafts();
        if (authMode === 'dev') {
          sessionStorage.removeItem(DEV_TOKEN_KEY);
          setState({ status: 'signedOut' });
          return;
        }
        await userManager().signoutRedirect();
      },
    }),
    [state, refresh],
  );

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>;
}

export function useAuth(): AuthApi {
  const ctx = useContext(AuthContext);
  if (!ctx) throw new Error('useAuth must be used inside AuthProvider');
  return ctx;
}

export function useMe(): Me {
  const { state } = useAuth();
  if (state.status !== 'signedIn') throw new Error('useMe requires a signed-in staff user');
  return state.me;
}
