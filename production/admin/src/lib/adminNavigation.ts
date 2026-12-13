import type { Me } from '../api/endpoints';

// Presentation only; the backend and restricted-runtime commands remain authoritative.
// Match the permissions on app.ts and listings.ts, not inferred roles or email domains.
type Identity = Pick<Me, 'accountType' | 'permissions' | 'canReopenRegistrations'>;
type Capabilities = { operations?: boolean; finance?: boolean };
type NavItem = { to: string; label: string };
export function visibleAdminNavigation(me: Identity, cap?: Capabilities): NavItem[] {
  if (me.accountType !== 'staff') return [];
  const has = (permission: string) => me.permissions.includes(permission);
  const items: NavItem[] = [];
  if (has('application.review')) items.push({to:'/approvals', label:'Review queue'});
  if (has('listing.review')) items.push({to:'/listings', label:'Listings in review'});
  if (me.canReopenRegistrations === true && has('application.approve')) {
    items.push({to:'/rejected-registrations', label:'Rejected registrations'});
  }
  if (me.canReopenRegistrations === true && has('settings.manage')) {
    items.push({to:'/shareholders', label:'Shareholders'});
  }
  if (cap?.operations === true || cap?.finance === true) {
    items.push({to:'/overrun', label:'Overrun funding'}, {to:'/sales-proceeds', label:'Sales and proceeds'});
  }
  if (has('treasury.manage')) items.push({to:'/treasury', label:'Treasury and withdrawals'}, {to:'/manual-topups', label:'Bank top-ups'});
  if (has('bank.verify')) items.push({to:'/bank-accounts', label:'Bank accounts'});
  if (has('settings.manage')) items.push({to:'/settings', label:'Settings'});
  return items;
}
