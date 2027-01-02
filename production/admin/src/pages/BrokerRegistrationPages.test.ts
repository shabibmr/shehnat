import { describe, expect, it } from 'vitest';
import type { BrokerRegistration } from '../api/brokerRegistrations';
import { submissionBody } from './BrokerRegistrationPages';

const file = (documentVersionId: string, documentType: 'trading_profile' | 'trade_licence' | 'broker_agreement') => ({ documentVersionId, documentType, filename: 'a.pdf', uploadedAt: '2027-01-02T00:00:00Z' });
const data: BrokerRegistration = {
  partyId: 'p', displayName: 'A', email: 'a@example.invalid', signedIn: true, kycStatus: 'approved', status: 'draft', version: 3, decisionReason: null, submitted: null,
  documents: [file('licence-new', 'trade_licence'), file('agreement', 'broker_agreement'), file('trading', 'trading_profile'), file('licence-old', 'trade_licence')],
};
const form = { traderType: 'business', tradingName: ' Amina Trading ', registrationCountryId: 'c', registrationNumber: 'R-1', activities: 'Rice', yearsOfExperience: '3', previousShipmentCount: '0' };

describe('Deal Broker submission', () => {
  it('sends the newest file of each kind and trims the text', () => {
    expect(submissionBody(form, data)).toEqual({
      version: 3, traderType: 'business', tradingName: 'Amina Trading', registrationCountryId: 'c', registrationNumber: 'R-1', activities: 'Rice',
      yearsOfExperience: 3, previousShipmentCount: 0, documentVersionId: 'trading', licenceVersionId: 'licence-new', agreementVersionId: 'agreement', acknowledged: true,
    });
  });
  it('never sends a licence for an individual trader, and does not need a registration number', () => {
    const body = submissionBody({ ...form, traderType: 'individual', registrationNumber: '' }, data);
    expect(body).not.toBeNull();
    expect(body).not.toHaveProperty('licenceVersionId');
    expect(body).not.toHaveProperty('registrationNumber');
  });
  it('waits for everything a business needs, and for the signed agreement', () => {
    const without = (kind: string) => ({ ...data, documents: data.documents.filter((d) => d.documentType !== kind) });
    expect(submissionBody({ ...form, registrationNumber: ' ' }, data)).toBeNull();
    for (const kind of ['trade_licence', 'broker_agreement', 'trading_profile']) expect(submissionBody(form, without(kind))).toBeNull();
    for (const years of ['', '101', '1.5', '-1']) expect(submissionBody({ ...form, yearsOfExperience: years }, data)).toBeNull();
    expect(submissionBody({ ...form, traderType: '' }, data)).toBeNull();
  });
});
