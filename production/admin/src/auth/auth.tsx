// Staff sign-in. Two modes:
//  - "firebase": Google, or a staff username and password, through Firebase Authentication. The backend
//    verifies the Firebase ID token (issuer securetoken.google.com/<project>).
//  - "dev": paste a bearer token by hand. Only honoured by the Vite dev server
//    (import.meta.env.DEV), so a production build can never enable it.
// The backend rejects tokens issued more than 15 minutes ago, while Firebase ID
// tokens live for an hour and are only refreshed near expiry, so the token
// provider forces a refresh once the current token is older than 10 minutes.
import { createContext, useCallback, useContext, useEffect, useMemo, useState, useRef, type ReactNode } from 'react';
import { initializeApp } from 'firebase/app';
import {
  EmailAuthProvider,
  GoogleAuthProvider,
  getMultiFactorResolver,
  multiFactor,
  TotpMultiFactorGenerator,
  type MultiFactorError,
  type MultiFactorResolver,
  type TotpSecret,
  getAuth,
  onAuthStateChanged,
  reauthenticateWithCredential,
  signInWithEmailAndPassword,
  signInWithPopup,
  signOut as fbSignOut,
  updatePassword,
  type Auth,
} from 'firebase/auth';
import { ApiError, setTokenProvider, setUnauthorizedHandler, invalidateApiSession } from '../api/client';
import { api, type Me } from '../api/endpoints';
import { clearAllDrafts } from '../lib/draft';
import { bindDraftOwner } from '../lib/draftStorage';
import { passwordSignInError, staffAddress } from './passwords';
import { createTokenReader } from './sessionToken';

export const authMode: 'firebase' | 'dev' =
  import.meta.env.DEV && import.meta.env.VITE_AUTH_MODE === 'dev' ? 'dev' : 'firebase';

const DEV_TOKEN_KEY = 'shehnat.admin.devToken';
const readFirebaseToken = createTokenReader();

let auth: Auth | null = null;
function firebaseAuth(): Auth {
  if (auth) return auth;
  const apiKey = import.meta.env.VITE_FIREBASE_API_KEY;
  const projectId = import.meta.env.VITE_FIREBASE_PROJECT_ID;
  if (!apiKey || !projectId) {
    throw new Error('Sign-in is not configured: set VITE_FIREBASE_API_KEY and VITE_FIREBASE_PROJECT_ID.');
  }
  auth = getAuth(initializeApp({ apiKey, projectId, authDomain: `${projectId}.firebaseapp.com` }));
  return auth;
}

// Resolves once Firebase has restored (or not) the previous session.
async function currentFirebaseUser() {
  const a = firebaseAuth();
  await a.authStateReady();
  return a.currentUser;
}

async function currentToken(): Promise<string | null> {
  if (authMode === 'dev') return sessionStorage.getItem(DEV_TOKEN_KEY);
  const user = await currentFirebaseUser();
  if (!user) return null;
  const token = await readFirebaseToken(user);
  if (firebaseAuth().currentUser?.uid !== user.uid) throw new Error('Session changed');
  return token;
}
setTokenProvider(currentToken);

type AuthState =
  | { status: 'loading' }
  | { status: 'signedOut'; error?: string; notice?: string; mfaRequired?: boolean }
  | { status: 'signedIn'; me: Me };

interface AuthApi {
  state: AuthState;
  signIn: () => Promise<void>;
  signInWithPassword: (username: string, password: string) => Promise<void>;
  hasAuthenticator: () => boolean;
  changePassword: (current: string, next: string, code: string) => Promise<void>;
  signInWithToken: (token: string) => Promise<void>;
  signOut: () => Promise<void>;
  refresh: () => Promise<void>;
  resolver: MultiFactorResolver | null;
  enrollment: TotpSecret | null;
  startEnrollment: () => Promise<void>;
  finishEnrollment: (code: string) => Promise<void>;
  completeChallenge: (factorUid: string, code: string) => Promise<void>;
  cancelMfa: () => Promise<void>;
}

const AuthContext = createContext<AuthApi | null>(null);

export function AuthProvider({ children }: { children: ReactNode }) {
  const [state, setState] = useState<AuthState>({ status: 'loading' });
  const [resolver, setResolver] = useState<MultiFactorResolver | null>(null);
  const [enrollment, setEnrollment] = useState<TotpSecret | null>(null);

  const generation = useRef(0);
  const acceptedScope = useRef<string|null>(null);
  const endApiSession = useCallback(() => {
    generation.current++;
    acceptedScope.current = null;
    invalidateApiSession();
  }, []);
  const refresh = useCallback(async () => {
    const attempt = ++generation.current;
    const stillCurrent = () => generation.current === attempt;
    let token: string | null;
    try {
      token = await currentToken();
    } catch (e) {
      if (stillCurrent()) {
        endApiSession();
        setState({ status: 'signedOut', error: 'Sign-in could not be verified.' });
      }
      return;
    }
    if (!stillCurrent()) return;
    if (!token) {
      endApiSession();
      setState({ status: 'signedOut' });
      return;
    }
    try {
      const me = await api.me();
      if (!stillCurrent()) return;
      if (me.accountType !== 'staff') {
        endApiSession();
        clearAllDrafts();
        setState({ status: 'signedOut', error: 'This account is not a staff account.' });
        return;
      }
      const scope = JSON.stringify([me.id, [...me.permissions].sort(), me.canReopenRegistrations===true]);
      // A changed server-authorized scope also invalidates in-flight response bodies.
      if (acceptedScope.current!==null && acceptedScope.current!==scope) invalidateApiSession();
      acceptedScope.current = scope;
      bindDraftOwner(sessionStorage, me.id);
      setState({ status: 'signedIn', me });
    } catch (e) {
      if (!stillCurrent()) return;
      endApiSession();
      if (e instanceof ApiError && e.code === 'staff_mfa_required' && authMode === 'firebase') {
        setState({ status: 'signedOut', mfaRequired: true });
        return;
      }
      const msg =
        e instanceof ApiError && e.status === 403
          ? 'This account is not active on Shehnat.'
          : e instanceof ApiError && e.status === 401
            ? 'Your session has ended. Sign in again.'
            : 'The server could not be reached.';
      setState({ status: 'signedOut', error: msg });
    }
  }, [endApiSession]);

  // A 401 mid-review shows the sign-in screen in place; the URL and any
  // drafts are kept, so the reviewer returns to the same page.
  useEffect(() => {
    setUnauthorizedHandler((code) => {
      // During initial sign-in, refresh owns the error and its MFA/customer messaging.
      if (acceptedScope.current===null) return;
      endApiSession();
      setState({ status: 'signedOut', ...(code === 'staff_mfa_required' && authMode === 'firebase' ? {mfaRequired:true} : {error:'Your session has ended. Sign in again.'}) });
    });
    return () => setUnauthorizedHandler(() => {});
  }, [endApiSession]);

  useEffect(() => {
    void refresh();
    if (authMode !== 'firebase') return;
    let a: Auth;
    try {
      a = firebaseAuth();
    } catch {
      return;
    }
    // Fires when the session ends elsewhere (sign-out in another tab, revoked user).
    let previous: string | null | undefined;
    return onAuthStateChanged(a, (u) => {
      const next = u?.uid ?? null;
      if (previous !== undefined && previous !== next) {
        endApiSession();
        setResolver(null);
        setEnrollment(null);
        clearAllDrafts();
        setState({ status: 'signedOut' });
        if (next) void refresh();
      }
      previous = next;
    });
  }, [refresh, endApiSession]);

  const value = useMemo<AuthApi>(
    () => ({
      state,
      refresh,
      resolver,
      enrollment,
      startEnrollment: async () => {
        try {
          const user = await currentFirebaseUser();
          if (!user || !user.emailVerified) throw new Error('Verified staff sign-in required.');
          if (multiFactor(user).enrolledFactors.length) {
            await fbSignOut(firebaseAuth());
            setState({ status: 'signedOut', error: 'Sign in again using your enrolled authenticator.' });
            return;
          }
          const session = await multiFactor(user).getSession();
          setEnrollment(await TotpMultiFactorGenerator.generateSecret(session));
        } catch {
          setState({ status: 'signedOut', mfaRequired: true, error: 'Could not start enrollment. Sign in again or contact your administrator.' });
        }
      },
      finishEnrollment: async (code) => {
        try {
          const user = await currentFirebaseUser();
          if (!user || !enrollment) throw new Error('Missing enrollment');
          await multiFactor(user).enroll(TotpMultiFactorGenerator.assertionForEnrollment(enrollment, code), 'SHEHNAT authenticator');
          setEnrollment(null);
          await fbSignOut(firebaseAuth());
          setState({ status: 'signedOut', error: 'Authenticator enrolled. Sign in again to verify your second factor.' });
        } catch {
          setState({ status: 'signedOut', mfaRequired: true, error: 'Enrollment failed. Check your authenticator code or sign in again.' });
        }
      },
      completeChallenge: async (factorUid, code) => {
        if (!resolver) return;
        try {
          await resolver.resolveSignIn(TotpMultiFactorGenerator.assertionForSignIn(factorUid, code));
          setResolver(null);
          setState({ status: 'loading' });
          await refresh();
        } catch {
          setState({ status: 'signedOut', error: 'Verification failed. Check the code and try again, or restart sign-in.' });
        }
      },
      cancelMfa: async () => {
        setResolver(null);
        setEnrollment(null);
        try { await fbSignOut(firebaseAuth()); } finally { setState({ status: 'signedOut' }); }
      },
      signIn: async () => {
        try {
          await signInWithPopup(firebaseAuth(), new GoogleAuthProvider());
          setState({ status: 'loading' });
          await refresh();
        } catch (e) {
          const code = (e as { code?: string }).code;
          if (code === 'auth/multi-factor-auth-required') {
            setResolver(getMultiFactorResolver(firebaseAuth(), e as MultiFactorError));
            setState({ status: 'signedOut' });
            return;
          }
          const msg =
            code === 'auth/popup-closed-by-user' || code === 'auth/cancelled-popup-request'
              ? undefined
              : code === 'auth/popup-blocked'
                ? 'The sign-in window was blocked. Allow pop-ups for this site and try again.'
                : (e as Error).message;
          setState({ status: 'signedOut', error: msg });
        }
      },
      signInWithPassword: async (username, password) => {
        try {
          await signInWithEmailAndPassword(firebaseAuth(), staffAddress(username), password);
          setState({ status: 'loading' });
          await refresh();
        } catch (e) {
          if ((e as { code?: string }).code === 'auth/multi-factor-auth-required') {
            setResolver(getMultiFactorResolver(firebaseAuth(), e as MultiFactorError));
            setState({ status: 'signedOut' });
            return;
          }
          setState({ status: 'signedOut', error: passwordSignInError(e) });
        }
      },
      hasAuthenticator: () => Boolean(auth?.currentUser && multiFactor(auth.currentUser).enrolledFactors.length),
      changePassword: async (current, next, code) => {
        const user = await currentFirebaseUser();
        if (!user?.email) throw new Error('Session changed');
        try {
          await reauthenticateWithCredential(user, EmailAuthProvider.credential(user.email, current));
        } catch (e) {
          if ((e as { code?: string }).code !== 'auth/multi-factor-auth-required') throw e;
          const second = getMultiFactorResolver(firebaseAuth(), e as MultiFactorError);
          const factor = second.hints.find((h) => h.factorId === 'totp');
          if (!factor) throw e;
          await second.resolveSignIn(TotpMultiFactorGenerator.assertionForSignIn(factor.uid, code));
        }
        await updatePassword(user, next);
        endApiSession();
        await fbSignOut(firebaseAuth());
        setState({ status: 'signedOut', notice: 'Password changed. Sign in with the new password.' });
      },
      signInWithToken: async (token: string) => {
        if (authMode !== 'dev') throw new Error('Token sign-in is disabled.');
        endApiSession();
        sessionStorage.setItem(DEV_TOKEN_KEY, token.trim());
        setState({ status: 'loading' });
        await refresh();
      },
      signOut: async () => {
        endApiSession();
        setState({ status: 'signedOut' });
        clearAllDrafts();
        setResolver(null);
        setEnrollment(null);
        if (authMode === 'dev') {
          sessionStorage.removeItem(DEV_TOKEN_KEY);
          setState({ status: 'signedOut' });
          return;
        }
        await fbSignOut(firebaseAuth());
        setState({ status: 'signedOut' });
      },
    }),
    [state, refresh, resolver, enrollment, endApiSession],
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
