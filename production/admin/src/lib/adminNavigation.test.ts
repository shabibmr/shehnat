import { describe, expect, it } from 'vitest';
import { visibleAdminNavigation } from './adminNavigation';

type Options = {permissions?: string[]; reopen?: boolean; cap?: {operations?: boolean; finance?: boolean}; accountType?: string; ownerRole?: boolean};
const sections = ({permissions = [], reopen = false, cap, accountType = 'staff', ownerRole = false}: Options = {}) =>
  visibleAdminNavigation({accountType, permissions, canReopenRegistrations: reopen}, cap, ownerRole);
const screens = (options?: Options) => sections(options).flatMap(section => section.items.map(item => item.to));

describe('Admin app structure', () => {
  it('lists every section for any staff member, in order', () => {
    expect(sections().map(section => section.label)).toEqual([
      'Dashboard', 'Masters', 'Investors', 'Brokers', 'Opportunities', 'Shipments & Payouts',
      'Treasury', 'Accounting', 'Users & Access', 'Documents', 'Reports',
    ]);
  });
  it('does not advertise screens for permissions a staff member lacks', () => {
    expect(screens()).toEqual([]);
    expect(screens({permissions: ['application.review']})).toEqual(['/approvals', '/investors/directory', '/investors/renewals','/investors/new', '/brokers/approvals', '/brokers/registrations', '/brokers/new']);
    expect(screens({permissions: ['listing.review']})).toEqual(['/listings']);
  });
  it('offers bank accounts only with the bank permission', () => {
    expect(screens({permissions: ['bank.verify']})).toEqual(['/bank-accounts']);
    expect(screens({permissions: ['treasury.manage']})).toEqual(['/investors/directory', '/investments', '/treasury', '/manual-topups']);
  });
  it('requires both the server owner flag and endpoint permission for owner links', () => {
    expect(screens({permissions: ['application.approve', 'settings.manage']})).toEqual(['/settings']);
    expect(screens({permissions: ['application.approve'], reopen: true})).toEqual(['/rejected-registrations']);
    expect(screens({permissions: ['settings.manage'], reopen: true})).toEqual(['/masters/products', '/masters/units', '/masters/ports', '/masters/countries', '/masters/currencies', '/settings', '/shareholders']);
    expect(screens({reopen: true})).toEqual([]);
  });
  it('offers owner-role screens only to the owner role', () => {
    expect(screens({ownerRole: true})).toEqual(['/deal-brokers', '/staff-directory', '/create-staff', '/roles', '/audit-log']);
  });
  it('offers the staff screens, but no other owner screen, to a staff manager', () => {
    expect(screens({permissions: ['staff.manage']})).toEqual(['/staff-directory', '/create-staff', '/roles']);
  });
  it('requires an explicit capability for financial workbenches', () => {
    expect(screens({cap: {operations: false, finance: false}})).toEqual([]);
    expect(screens({cap: {finance: true}})).toEqual(['/opportunities/all', '/opportunities/funding', '/shipments', '/sales-proceeds', '/overrun']);
    expect(screens({cap: {operations: true}})).toEqual(['/opportunities/all', '/opportunities/funding', '/shipments', '/sales-proceeds', '/overrun']);
  });
  it('does not expose staff navigation to a customer', () => {
    expect(sections({permissions: ['application.review'], reopen: true, ownerRole: true, accountType: 'customer'})).toEqual([]);
  });
});
