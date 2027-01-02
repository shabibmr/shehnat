import type { NewRole } from '../api/staffIdentity';
import { humanize } from './format';

export type Tick = NewRole['permissions'][number];

// What a custom role can be given, in screen order. The server holds the same list.
export const ticks: readonly { code: Tick; label: string; needs?: Tick }[] = [
  { code: 'application.review', label: 'Review applications' },
  { code: 'application.approve', label: 'Approve applications', needs: 'application.review' },
  { code: 'listing.review', label: 'Review listings', needs: 'application.review' },
  { code: 'listing.approve', label: 'Approve listings', needs: 'listing.review' },
  { code: 'bank.verify', label: 'Verify bank accounts' },
  { code: 'treasury.manage', label: 'Treasury' },
  { code: 'shipment.operate', label: 'Shipment operations' },
  { code: 'staff.manage', label: 'Manage staff' },
];

// The only ticks that go with Manage staff. Everything else is the owner's to hand out.
const withManageStaff: readonly string[] = ['application.review', 'listing.review', 'staff.manage'];

/** True when adding this tick would pair Manage staff with approving, money or Shipment work. */
export const tickBlocked = (selected: readonly Tick[], code: Tick) =>
  code === 'staff.manage' ? selected.some((t) => !withManageStaff.includes(t)) : selected.includes('staff.manage') && !withManageStaff.includes(code);

// Held by built-in roles only.
const builtInOnly: Record<string, string> = {
  'settings.manage': 'Settings',
  'category.manage': 'Categories',
  'shareholder.manage': 'Shareholders',
  'audit.read': 'Audit log',
};

export const permissionLabel = (code: string) => ticks.find((t) => t.code === code)?.label ?? builtInOnly[code] ?? humanize(code);

/** Built-in roles are stored with their code as the name; custom names are shown as typed. */
export const roleLabel = (role: { code: string; name: string; system?: boolean }) => (role.system ?? !role.code.startsWith('custom_') ? humanize(role.code) : role.name);

/** Ticking adds what that tick needs; unticking removes what needed it. */
export function toggleTick(selected: readonly Tick[], code: Tick, on: boolean): Tick[] {
  const chosen = new Set(selected);
  if (on) {
    for (let next: Tick | undefined = code; next; next = ticks.find((t) => t.code === next)?.needs) chosen.add(next);
  } else {
    chosen.delete(code);
    // `ticks` lists a tick after the one it needs, so one pass clears the whole chain.
    for (const t of ticks) if (t.needs && !chosen.has(t.needs)) chosen.delete(t.code);
  }
  return ticks.filter((t) => chosen.has(t.code)).map((t) => t.code);
}
