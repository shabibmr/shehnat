import { describe, expect, it } from 'vitest';
import { investorQuery } from './investors';

describe('investor directory filters', () => {
  it('keeps supported filters and trims the search', () => {
    expect(investorQuery(new URLSearchParams({ search: '  amal ', kyc: 'approved', expiry: 'expired' })).toString()).toBe(
      'search=amal&kyc=approved&expiry=expired',
    );
  });
  it('drops unknown values and keys', () => {
    expect(investorQuery(new URLSearchParams({ status: 'deleted', kyc: '', limit: '9999', search: ' ' })).toString()).toBe('');
  });
});
