// Typed wrappers for the staff endpoints the minimal Admin uses.
// Types are hand-written from production/backend/src for now. Once the backend
// is running with ENABLE_SWAGGER=true, `npm run gen:api` writes the OpenAPI
// types to src/api/schema.d.ts; switch these over to it when the backend adds
// response schemas.
import { request, requestBlob } from './client';

export type Cents = string; // PostgreSQL bigint arrives as a string

export interface Me {
  id: string;
  accountType: 'staff' | 'customer' | string;
  partyId: string | null;
  permissions: string[];
}

export type SubjectType =
  | 'identity_kyc'
  | 'investor_registration'
  | 'manager_registration'
  | 'kyc_renewal'
  | 'listing_review'
  | 'treasury_funding'
  | string;

export interface ApprovalRequest {
  id: string;
  subject_type: SubjectType;
  status: string;
  current_step_id: string;
  assigned_to: string | null;
  version: number;
}

export interface KycDocument {
  id: string;
  document_type: string;
  mime_type: string;
  size_bytes: number | string;
}

export interface KycCheck {
  id?: string;
  check_type?: string;
  result?: string;
  notes?: string;
  created_at?: string;
  [key: string]: unknown;
}

export interface KycReview {
  applicationId: string;
  revision: number;
  version: number;
  displayName: string | null;
  submission: Record<string, unknown>;
  documents: KycDocument[];
  checks: KycCheck[];
}

export interface StaffListing {
  id: string;
  listing_number: string;
  status: string;
  version: number;
  name: string;
  funding_target_cents: Cents;
  expected_sale_cents: Cents;
  cycle_days: number;
}

export interface MarketAssessment {
  id: string;
  market_price_cents: Cents | null;
  assessment: string | null;
  outcome: string;
  assessed_by: string;
  created_at: string;
}

export interface ListingReview {
  id: string;
  listingId: string;
  revision: number;
  version: number;
  assessments: MarketAssessment[];
}

export type DecisionAction = 'approve' | 'reject' | 'return';

export interface Decision {
  version: number;
  action: DecisionAction;
  reason?: string;
}

export const api = {
  me: () => request<Me>('GET', '/api/v1/me'),

  approvals: () => request<{ items: ApprovalRequest[] }>('GET', '/api/v1/staff/approvals'),
  assign: (id: string, version: number, assigneeId: string) =>
    request<ApprovalRequest>('POST', `/api/v1/staff/approvals/${id}/actions`, {
      action: 'assign',
      assigneeId,
      version,
    }),
  unassign: (id: string, version: number) =>
    request<ApprovalRequest>('POST', `/api/v1/staff/approvals/${id}/actions`, {
      action: 'unassign',
      version,
    }),

  kycReview: (id: string) => request<KycReview>('GET', `/api/v1/staff/kyc/${id}`),
  kycCheck: (
    id: string,
    body: { version: number; checkType: 'identity' | 'address' | 'sanctions'; result: 'pass' | 'fail' | 'review'; notes: string },
  ) => request<{ checkId: string; version: number }>('POST', `/api/v1/staff/kyc/${id}/checks`, body),
  kycDecision: (id: string, body: Decision) => request<unknown>('POST', `/api/v1/staff/kyc/${id}/decision`, body),
  kycDocument: (id: string, documentId: string) =>
    requestBlob(`/api/v1/staff/kyc/${id}/documents/${documentId}`),

  // Response shape not pinned down yet; rendered generically.
  managerApplication: (id: string) =>
    request<Record<string, unknown>>('GET', `/api/v1/staff/manager-applications/${id}`),
  managerDecision: (id: string, body: Decision & { exposureLimitCents?: Cents; tradingVerified?: boolean }) =>
    request<unknown>('POST', `/api/v1/staff/manager-applications/${id}/decision`, body),
  managerDocument: (id: string, documentId: string) =>
    requestBlob(`/api/v1/staff/manager-applications/${id}/documents/${documentId}`),

  staffListings: () => request<{ items: StaffListing[] }>('GET', '/api/v1/staff/listings'),
  staffListing: (id: string) => request<Record<string, unknown>>('GET', `/api/v1/staff/listings/${id}`),

  listingReview: (id: string) => request<ListingReview>('GET', `/api/v1/staff/listing-reviews/${id}`),
  listingDecision: (id: string, body: Decision) =>
    request<unknown>('POST', `/api/v1/staff/listing-reviews/${id}/decision`, body),
};

// Screen labels for approval subjects. "Deal Broker" is the product term (see
// GLOSSARY.md); the API and database keep the legacy name "manager".
const subjectLabels: Record<string, string> = {
  identity_kyc: 'Identity KYC',
  investor_registration: 'Investor registration',
  manager_registration: 'Deal Broker registration',
  kyc_renewal: 'KYC renewal',
  listing_review: 'Listing review',
  treasury_funding: 'Treasury funding',
};

export function subjectLabel(t: SubjectType): string {
  return subjectLabels[t] ?? t;
}

// Where each approval subject is reviewed in this app.
export function reviewPath(r: Pick<ApprovalRequest, 'id' | 'subject_type'>): string | null {
  switch (r.subject_type) {
    case 'identity_kyc':
      return `/kyc/${r.id}`;
    case 'manager_registration':
      return `/deal-broker-registrations/${r.id}`;
    case 'listing_review':
      return `/listing-reviews/${r.id}`;
    default:
      return null; // not handled in the minimal Admin yet
  }
}
