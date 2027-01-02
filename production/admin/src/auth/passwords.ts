// Username sign-in. Firebase needs an email address, so the username becomes a hidden one
// that can never receive mail. Migration 243 holds the same rule. No screen shows the address.
export const staffAddress = (username: string): string => `${username.trim().toLowerCase()}@staff.shehnat.invalid`;
export const validUsername = (value: string): boolean => value.length >= 3 && value.length <= 30 && /^[a-z][a-z0-9]*([._-][a-z0-9]+)*$/.test(value);
export const validNewPassword = (value: string): boolean => value.length >= 12 && value.length <= 128;

const wrong = ['auth/invalid-credential', 'auth/invalid-login-credentials', 'auth/wrong-password', 'auth/user-not-found', 'auth/invalid-email', 'auth/missing-password'];
const shared: Record<string, string> = {
  'auth/too-many-requests': 'Too many attempts. Wait a few minutes and try again.',
  'auth/network-request-failed': 'The sign-in service could not be reached. Check your connection and try again.',
  'auth/operation-not-allowed': 'Username sign-in is not switched on. Tell the owner.',
};
const codeOf = (e: unknown): string => (e as { code?: string } | null)?.code ?? '';

/** One message for every wrong username or password, so nobody can test which usernames exist. */
export function passwordSignInError(e: unknown): string {
  const code = codeOf(e);
  if (wrong.includes(code)) return 'Wrong username or password.';
  if (code === 'auth/user-disabled') return 'This account is not active on Shehnat.';
  return shared[code] ?? 'Sign-in failed. Try again.';
}
export function passwordChangeError(e: unknown): string {
  const code = codeOf(e);
  if (wrong.includes(code)) return 'The current password is wrong.';
  if (code === 'auth/invalid-verification-code') return 'The authenticator code is wrong or has expired.';
  if (code === 'auth/weak-password' || code === 'auth/password-does-not-meet-requirements') return 'Choose a stronger password.';
  return shared[code] ?? 'The password was not changed. Try again.';
}
