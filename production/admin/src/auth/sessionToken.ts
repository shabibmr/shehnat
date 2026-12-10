// Refresh on demand before the backend's 15-minute maximum token age.
export const MAX_TOKEN_AGE_S = 600;
export interface TokenUser {
  getIdTokenResult(): Promise<{ token: string; issuedAtTime: string }>;
  getIdToken(forceRefresh: boolean): Promise<string>;
}
export function createTokenReader(now = Date.now) {
  const pending = new WeakMap<TokenUser, Promise<string>>();
  return async (user: TokenUser): Promise<string> => {
    const first = await user.getIdTokenResult();
    const age = now() / 1000 - Date.parse(first.issuedAtTime) / 1000;
    if (Number.isFinite(age) && age >= -30 && age < MAX_TOKEN_AGE_S) return first.token;
    const existing = pending.get(user);
    if (existing) return existing;
    const refresh = user.getIdToken(true);
    pending.set(user, refresh);
    try { return await refresh; } finally {
      if (pending.get(user) === refresh) pending.delete(user);
    }
  };
}
