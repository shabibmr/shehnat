import { describe, expect, it } from 'vitest';
import { renderToStaticMarkup } from 'react-dom/server';
import { MemoryRouter } from 'react-router';
import type { InvestorProfile } from '../api/investors';
import { InvestorDetails } from './InvestorPage';

const sparse: InvestorProfile = {
  partyId: '00000000-0000-4000-8000-000000000001',
  account: {
    partyNumber: 'P-1', displayName: 'Shown name', email: 'a@example.invalid', emailVerifiedAt: null, loginStatus: 'active', status: 'active',
    kycStatus: 'not_submitted', kycVerifiedAt: null, idExpiryDate: null, preferredLanguage: 'en', createdAt: '2027-01-01T00:00:00Z', activeRestrictions: 0, roles: [],
  },
  identity: { firstName: 'Legal', middleName: null, lastName: null, dateOfBirth: null, nationality: null, residence: null, occupation: null, sourceOfFunds: null, mobile: null, address: null },
  applications: [], documents: [], bankAccounts: [], money: { walletBalanceCents: '0', investedCents: '0' },
};
const render = (data: InvestorProfile) => renderToStaticMarkup(<MemoryRouter><InvestorDetails data={data} /></MemoryRouter>);

describe('investor profile', () => {
  it('renders a sparse unverified profile and keeps legal and display names apart', () => {
    const html = render(sparse);
    expect(html).toContain('Shown name');
    expect(html).toContain('Legal name');
    expect(html).toContain('Not recorded');
    expect(html).toContain('No bank accounts.');
  });
  it('marks a past ID date as expired', () => {
    expect(render({ ...sparse, account: { ...sparse.account, idExpiryDate: '2020-01-01' } })).toContain('2020-01-01 · Expired');
  });
  it('says when a role cannot see a group instead of showing it as empty', () => {
    const html = render({ ...sparse, identity: null, applications: null, documents: null, bankAccounts: null, money: null });
    expect(html.match(/Your role cannot see this\./g)).toHaveLength(7);
    expect(html).not.toContain('No bank accounts.');
  });
});
