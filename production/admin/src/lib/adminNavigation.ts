import type { Me } from '../api/endpoints';

// Presentation only; the backend and restricted-runtime commands remain authoritative.
// Match the permissions on app.ts and listings.ts, not inferred roles or email domains.
type Identity = Pick<Me, 'accountType' | 'permissions' | 'canReopenRegistrations'>;
type Capabilities = { operations?: boolean; finance?: boolean };
export type NavItem = { to: string; label: string };
export type NavSection = {
  to: string;
  label: string;
  items: NavItem[];
  /** What this section still lacks, shown on its page so nothing looks finished when it is not. */
  missing?: string[];
};

// Every section is listed for every staff member; only the screens inside are permission-gated.
export function visibleAdminNavigation(me: Identity, cap?: Capabilities, ownerRole = false): NavSection[] {
  if (me.accountType !== 'staff') return [];
  const has = (permission: string) => me.permissions.includes(permission);
  const reopen = me.canReopenRegistrations === true;
  const financial = cap?.operations === true || cap?.finance === true;
  const when = (allowed: boolean, to: string, label: string): NavItem[] => (allowed ? [{ to, label }] : []);
  return [
    {
      to: '/dashboard',
      label: 'Dashboard',
      items: when(has('application.review'), '/approvals', 'Review queue'),
    },
    {
      to: '/masters',
      label: 'Masters',
      items: [
        ...when(reopen && has('settings.manage'), '/masters/products', 'Products'),
        ...when(has('settings.manage'), '/settings', 'Settings'),
      ],
      missing: ['Port master: there is no port table or API yet.'],
    },
    {
      to: '/investors',
      label: 'Investors',
      items: [
        ...when(has('application.review') || has('treasury.manage'), '/investors/directory', 'Investor directory'),
        ...when(has('application.review'), '/investors/renewals', 'KYC renewals'),
        ...when(has('application.review'), '/investors/new', 'Create investor'),
        ...when(has('treasury.manage'), '/investments', 'Add investment'),
        ...when(has('bank.verify'), '/bank-accounts', 'Bank accounts'),
        ...when(reopen && has('application.approve'), '/rejected-registrations', 'Rejected registrations'),
      ],
    },
    {
      to: '/brokers',
      label: 'Brokers',
      items: [
        ...when(ownerRole, '/deal-brokers', 'Deal Brokers'),
        ...when(has('application.review'), '/brokers/approvals', 'Pending approvals'),
      ],
    },
    {
      to: '/opportunities',
      label: 'Opportunities',
      items: [
        ...when(ownerRole, '/posted-opportunities', 'Posted Opportunities'),
        ...when(ownerRole, '/active-deals', 'Active deals'),
        ...when(has('listing.review'), '/listings', 'Listings in review'),
      ],
      missing: ownerRole ? undefined : ['Listings outside review (live, completed, rejected): only the owner can list them.'],
    },
    {
      to: '/shipments-payouts',
      label: 'Shipments & Payouts',
      items: [
        ...when(ownerRole, '/shipments', 'Current shipments'),
        ...when(financial, '/sales-proceeds', 'Sales and proceeds'),
        ...when(financial, '/overrun', 'Overrun funding'),
      ],
      missing: [
        ...(ownerRole ? [] : ['A list of all shipments: only the owner can list them. Open a shipment from its listing.']),
        'Withdrawal payouts are handled under Treasury.',
      ],
    },
    {
      to: '/treasury-desk',
      label: 'Treasury',
      items: [
        ...when(has('treasury.manage'), '/treasury', 'Treasury and withdrawals'),
        ...when(has('treasury.manage'), '/manual-topups', 'Bank top-ups'),
        ...when(reopen && has('settings.manage'), '/shareholders', 'Shareholders'),
      ],
    },
    {
      to: '/accounting',
      label: 'Accounting',
      items: [],
      missing: ['Journal entries, account statements and trial balance: there is no staff API for them yet.'],
    },
    {
      to: '/users-access',
      label: 'Users & Access',
      items: [
        ...when(ownerRole, '/staff-directory', 'Staff directory'),
        ...when(ownerRole, '/create-staff', 'Create staff'),
        ...when(ownerRole, '/audit-log', 'Audit log'),
      ],
      missing: ['Editing role permissions: there is no API for it.'],
    },
    {
      to: '/documents',
      label: 'Documents',
      items: [],
      missing: ['A central document library: documents are opened inside each KYC, registration, listing or shipment screen.'],
    },
    { to: '/reports', label: 'Reports', items: [] },
  ];
}
