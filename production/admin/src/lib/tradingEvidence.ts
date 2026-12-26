import type { DealBrokerRegistration } from '../api/endpoints';

/** Bind a manual attestation to the exact displayed request, version and evidence.
 * This is a UI guard, not proof of document authenticity or server authorization.
 */
export function tradingEvidenceKey(requestId: string, review: DealBrokerRegistration | undefined): string | null {
  if (!requestId || !review || !review.applicationId ||
      !Number.isSafeInteger(review.version) || review.version < 1 ||
      !Array.isArray(review.documents)) return null;
  const primary = review.profile?.documentVersionId;
  if (typeof primary !== 'string' || !primary ||
      !review.documents.some(d => d.id === primary && d.document_type === 'trading_profile')) return null;
  const documents = review.documents.map(d => [d.id, d.document_type, d.mime_type]);
  if (documents.some(d => d.some(value => typeof value !== 'string' || !value)) ||
      new Set(documents.map(d => d[0])).size !== documents.length) return null;
  return JSON.stringify([requestId, review.applicationId, review.version, primary,
    documents.map(d => JSON.stringify(d)).sort()]);
}
