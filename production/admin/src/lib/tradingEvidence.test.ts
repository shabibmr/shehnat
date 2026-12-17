import { describe, expect, it } from 'vitest';
import type { DealBrokerRegistration } from '../api/endpoints';
import { tradingEvidenceKey } from './tradingEvidence';

const review: DealBrokerRegistration = {
  applicationId: 'application', version: 2, canOverrideExposureLimit: false,
  defaultExposureLimitCents: '10000', exposureSettingVersion: 1,
  profile: { documentVersionId: 'proof' },
  documents: [{ id: 'proof', document_type: 'trading_profile', mime_type: 'application/pdf' }],
};

describe('trading evidence attestation binding', () => {
  it('requires the current linked trading profile, not simply any uploaded file', () => {
    expect(tradingEvidenceKey('request', review)).not.toBeNull();
    for (const candidate of [
      { ...review, documents: [] },
      { ...review, profile: {} },
      { ...review, documents: [{ ...review.documents[0]!, document_type: 'passport' }] },
      { ...review, documents: [{ ...review.documents[0]!, id: 'foreign' }] },
      { ...review, documents: [...review.documents, ...review.documents] },
    ]) expect(tradingEvidenceKey('request', candidate)).toBeNull();
  });
  it('invalidates attestation on request, revision, application or evidence change', () => {
    const key = tradingEvidenceKey('request', review);
    expect(tradingEvidenceKey('other', review)).not.toBe(key);
    expect(tradingEvidenceKey('request', { ...review, version: 3 })).not.toBe(key);
    expect(tradingEvidenceKey('request', { ...review, applicationId: 'other' })).not.toBe(key);
    expect(tradingEvidenceKey('request', { ...review, documents: [
      ...review.documents, { id: 'extra', document_type: 'trade_license', mime_type: 'application/pdf' },
    ] })).not.toBe(key);
  });
  it('does not invalidate solely because the evidence order changed', () => {
    const documents = [...review.documents, { id: 'extra', document_type: 'trade_license', mime_type: 'application/pdf' }];
    expect(tradingEvidenceKey('request', { ...review, documents })).toBe(
      tradingEvidenceKey('request', { ...review, documents: [...documents].reverse() }));
  });
});
