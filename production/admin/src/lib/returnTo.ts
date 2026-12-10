// Where to go after the OIDC redirect: only same-app paths, never a full URL
// or a protocol-relative one (open-redirect protection).
export function safeReturnTo(v: unknown): string {
  return typeof v === 'string' && v.startsWith('/') && !v.startsWith('//') && !v.startsWith('/\\') && !v.startsWith('/callback')
    ? v
    : '/';
}
