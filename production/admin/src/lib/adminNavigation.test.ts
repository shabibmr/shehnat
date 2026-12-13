import { describe, expect, it } from 'vitest';
import { visibleAdminNavigation } from './adminNavigation';

const paths = (permissions: string[], owner = false, cap?: {operations?: boolean; finance?: boolean}, accountType = 'staff') =>
  visibleAdminNavigation({accountType, permissions, canReopenRegistrations:owner}, cap).map(item => item.to);

describe('permission-aware Admin navigation', () => {
  it('does not advertise routes for permissions a staff member lacks', () => {
    expect(paths([])).toEqual([]);
    expect(paths(['application.review'])).toEqual(['/approvals']);
    expect(paths(['listing.review'])).toEqual(['/listings']);
  });
  it('offers bank accounts only with the bank permission', () => {
    expect(paths(['bank.verify'])).toEqual(['/bank-accounts']);
    expect(paths(['treasury.manage'])).toEqual(['/treasury','/manual-topups']);
  });
  it('requires both the server owner flag and endpoint permission for owner links', () => {
    expect(paths(['application.approve','settings.manage'])).toEqual(['/settings']);
    expect(paths(['application.approve'],true)).toEqual(['/rejected-registrations']);
    expect(paths(['settings.manage'],true)).toEqual(['/shareholders','/settings']);
    expect(paths([],true)).toEqual([]);
  });
  it('requires an explicit capability for financial workbenches and hides them if unavailable', () => {
    expect(paths([],false,{operations:false,finance:false})).toEqual([]);
    expect(paths([],false,{finance:true})).toEqual(['/overrun','/sales-proceeds']);
    expect(paths([],false,{operations:true})).toEqual(['/overrun','/sales-proceeds']);
  });
  it('does not expose staff navigation to a customer', () => {
    expect(paths(['application.review','settings.manage'],true,{finance:true},'customer')).toEqual([]);
  });
  it('recomputes after revocation instead of retaining previous permissions', () => {
    expect(paths(['application.review','listing.review'])).toEqual(['/approvals','/listings']);
    expect(paths(['listing.review'])).toEqual(['/listings']);
  });
});
