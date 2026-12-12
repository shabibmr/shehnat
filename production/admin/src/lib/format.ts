// Money arrives from the API as integer cents. PostgreSQL bigint columns come
// through as strings, so accept string, number or bigint and never use floats.
export function usd(cents: string | number | bigint | null | undefined): string {
  if (cents === null || cents === undefined || cents === '') return '—';
  // A numeric value beyond the safe-integer range has already lost precision.
  if (typeof cents === 'number' && !Number.isSafeInteger(cents)) return '—';
  if (typeof cents === 'string' && !/^-?[0-9]+$/.test(cents)) return '—';
  let v: bigint;
  try {
    v = BigInt(cents);
  } catch {
    return '—';
  }
  const negative = v < 0n;
  if (negative) v = -v;
  const whole = (v / 100n).toString().replace(/\B(?=(\d{3})+(?!\d))/g, ',');
  const fraction = (v % 100n).toString().padStart(2, '0');
  return `${negative ? '-' : ''}USD ${whole}.${fraction}`;
}

// Converts a dollar amount typed by staff ("12,500.5") to a cents string.
// Returns null for anything that is not a non-negative amount with at most 2 decimals.
export function usdToCents(input: string): string | null {
  const raw = input.trim();
  if (!/^(?:\d+|\d{1,3}(?:,\d{3})+)(?:\.\d{1,2})?$/.test(raw)) return null;
  const s = raw.replace(/,/g, '');
  const m = /^(\d{1,16})(?:\.(\d{1,2}))?$/.exec(s);
  if (!m) return null;
  const cents = BigInt(m[1]!) * 100n + BigInt((m[2] ?? '').padEnd(2, '0'));
  return cents.toString();
}

const dateFmt = new Intl.DateTimeFormat('en-GB', {
  dateStyle: 'medium',
  timeStyle: 'short',
  timeZone: 'UTC',
});

export function dateTime(iso: string | null | undefined): string {
  if (!iso) return '—';
  const d = new Date(iso);
  return Number.isNaN(d.getTime()) ? '—' : `${dateFmt.format(d)} UTC`;
}

// "identity_kyc" -> "Identity kyc"; sentence case per the design system.
export function humanize(code: string | null | undefined): string {
  if (!code) return '—';
  const s = code.replace(/[_-]+/g, ' ').trim();
  return s.charAt(0).toUpperCase() + s.slice(1);
}

export function bytes(n: number | string | null | undefined): string {
  const v = Number(n);
  if (!Number.isFinite(v)) return '—';
  if (v < 1024) return `${v} B`;
  if (v < 1024 * 1024) return `${(v / 1024).toFixed(1)} KB`;
  return `${(v / 1024 / 1024).toFixed(1)} MB`;
}
