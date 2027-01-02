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
  const staffAdmin = ownerRole || has('staff.manage');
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
        ...when(reopen && has('settings.manage'), '/masters/units', 'Units'),
        ...when(reopen && has('settings.manage'), '/masters/ports', 'Ports'),
        ...when(reopen && has('settings.manage'), '/masters/countries', 'Countries'),
        ...when(reopen && has('settings.manage'), '/masters/currencies', 'Currencies'),
        ...when(has('settings.manage'), '/settings', 'Settings'),
      ],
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
        ...when(has('application.review'), '/brokers/registrations', 'Registrations in progress'),
        ...when(has('application.review'), '/brokers/new', 'Create Deal Broker'),
      ],
    },
    {
      to: '/opportunities',
      label: 'Opportunities',
      items: [
        ...when(has('listing.review'), '/listings', 'Listings in review'),
        ...when(financial, '/opportunities/all', 'All opportunities'),
        ...when(financial, '/opportunities/funding', 'Funding progress'),
      ],
    },
    {
      to: '/shipments-payouts',
      label: 'Shipments & Payouts',
      items: financial
        ? [{ to: '/shipments', label: 'Shipments' }, { to: '/sales-proceeds', label: 'Sales and proceeds' }, { to: '/overrun', label: 'Overrun funding' }]
        : [],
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
        ...when(staffAdmin, '/staff-directory', 'Staff directory'),
        ...when(staffAdmin, '/create-staff', 'Create staff'),
        ...when(staffAdmin, '/roles', 'Roles'),
        ...when(ownerRole, '/audit-log', 'Audit log'),
      ],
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
