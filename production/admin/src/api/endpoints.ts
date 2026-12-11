// Typed wrappers for the staff endpoints. Prefer generated response types
// where the backend contract is complete; remaining hand-written contracts
// are tracked in ADM-010.
import { request, requestBlob } from './client';
import type { paths } from './schema';

type ReadPath = '/api/v1/me' | '/api/v1/staff/approvals' |
  '/api/v1/staff/approvals/{id}/reviewers' | '/api/v1/meta/countries' |
  '/api/v1/meta/categories' | '/api/v1/staff/registrations/rejected' |
  '/api/v1/staff/master-data/{kind}' | '/api/v1/staff/shareholder-candidates' |
  '/api/v1/staff/listing-reviews/{id}/shareholder';
type ReadResponse<P extends ReadPath> = paths[P]['get']['responses'][200]['content']['application/json'];
type PostPath = '/api/v1/staff/approvals/{id}/actions' | '/api/v1/staff/registrations/{id}/reopen' |
  '/api/v1/staff/kyc/{id}/checks' | '/api/v1/staff/kyc/{id}/decision' |
  '/api/v1/staff/manager-applications/{id}/decision' |
  '/api/v1/staff/listing-reviews/{id}/shareholder' | '/api/v1/staff/master-data/{kind}/categories' |
  '/api/v1/staff/master-data/prohibited-goods' | '/api/v1/staff/master-data/country-restrictions' |
  '/api/v1/staff/master-data/country-restrictions/{id}/revoke';
type PostResponse<P extends PostPath> = paths[P]['post']['responses'][200]['content']['application/json'];
type PostBody<P extends PostPath> = paths[P]['post']['requestBody']['content']['application/json'];
type ExposureOperation = paths['/api/v1/staff/settings/manager-default-exposure']['patch'];
type ExposureResponse = ExposureOperation['responses'][200]['content']['application/json'];

export type Cents = string; // PostgreSQL bigint arrives as a string

export type Me = ReadResponse<'/api/v1/me'>;

export type SubjectType =
  | 'identity_kyc'
  | 'investor_registration'
  | 'manager_registration'
  | 'kyc_renewal'
  | 'listing_review'
  | 'treasury_funding'
  | string;

export type ApprovalRequest = ReadResponse<'/api/v1/staff/approvals'>['items'][number];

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
  submission: KycSubmission;
  documents: KycDocument[];
  checks: KycCheck[];
}

export interface StaffListing {
  shareholder?: {shareholderListing:boolean;managerShareholder?:boolean;waiverRequested:boolean;financialExecutionEnabled:boolean};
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

export interface ListingEvidence {id:string;mime_type:string;size_bytes:string;purpose:string}
export interface ListingReview {
  id: string;
  listingId: string;
  revision: number;
  version: number;
  assessments: MarketAssessment[];
  documents?: ListingEvidence[];
}

// The decrypted KYC snapshot is the submit request body (kyc-routes.ts).
export interface KycSubmission {
  dateOfBirth?: string;
  nationalityId?: string;
  residenceId?: string;
  occupation?: string;
  sourceOfFunds?: string;
  idType?: 'passport' | 'national_id' | 'drivers_licence' | 'residence_permit' | string;
  idNumber?: string;
  documentVersionIds?: string[];
  acknowledged?: boolean;
  [key: string]: unknown;
}

// Deal Broker registration ("manager application" in the API, manager.ts).
// `profile` is the decrypted form the Deal Broker submitted.
export interface DealBrokerRegistration {
  defaultExposureLimitCents?: Cents | null;
  exposureSettingVersion?: number | null;
  canOverrideExposureLimit?: boolean;
  applicationId: string;
  version: number;
  profile: {
    tradingName?: string;
    registrationCountryId?: string;
    registrationNumber?: string;
    activities?: string;
    yearsOfExperience?: number;
    previousShipmentCount?: number;
    documentVersionId?: string;
    acknowledged?: boolean;
    [key: string]: unknown;
  };
  documents: { id: string; mime_type: string; document_type: string }[];
}

export type Country = ReadResponse<'/api/v1/meta/countries'>['items'][number];

export type Category = ReadResponse<'/api/v1/meta/categories'>['items'][number];

export interface Setting {
  key: string;
  value: unknown;
  value_type: string;
  category: string;
  is_editable: boolean;
  version: number;
}

export type AssessmentOutcome = 'acceptable' | 'unacceptable' | 'review';

// Staff listing detail (listings.ts `detail`). numeric(…) columns arrive as strings.
export interface ListingPlan {
  id: string;
  revision: number;
  name: string;
  category_id: string;
  origin_country_id: string;
  destination_country_id: string;
  manager_capital_pct: string; // Deal Broker deposit %
  investor_profit_pct: string; // Investor share %
  minimum_investment_cents: Cents;
  funding_target_cents: Cents;
  expected_sale_cents: Cents;
  cycle_days: number;
  product_certificate: string | null;
  created_at: string;
}

export interface ShipmentStep {
  id: string;
  sequence_no: number;
  name: string;
  owner_kind: 'manager' | 'operations' | string;
  planned_duration_days: number;
  planned_cost_cents: Cents;
  stage_no: number | null;
  verification_required: boolean;
  status: string;
  requirements: { document_type: string; required: boolean }[];
}

export interface Shipment {
  id: string;
  shipment_number: number;
  name: string;
  planned_start_days: number;
  expected_goods_cost_cents: Cents;
  expected_sale_cents: Cents;
  container_description: string | null;
  items: { id: string; description: string; quantity: string; unit: string }[];
  steps: ShipmentStep[];
}

export interface ListingDetail {
  approvedShareholder?: {shareholder_listing:boolean;deposit_waived:boolean;manager_shareholder:boolean;stand_in_bps:number|null;stand_in_cents:Cents|null;shareholder_share_bps:number;reserve_share_bps:number;stand_in_funded:boolean;stand_in_refunded:boolean}|null;
  shareholder?: {shareholderListing:boolean;managerShareholder?:boolean;waiverRequested:boolean;financialExecutionEnabled:boolean};
  listing: { id: string; listing_number: string; status: string; current_revision: number; created_at: string };
  plan: ListingPlan | null;
  shipments?: Shipment[];
  parties?: { role_code: 'manager' | 'buyer' | 'supplier' | string; counterparty_name: string | null; country_id: string | null }[];
  evidence?: { document_version_id: string; purpose: string }[];
  totals?: { calculated_target_cents: Cents; calculated_sale_cents: Cents; calculated_cycle_days: number | string };
}

export type DecisionAction = 'approve' | 'reject' | 'return';

export interface Decision {
  version: number;
  action: DecisionAction;
  reason?: string;
}

export type RejectedRegistration = ReadResponse<'/api/v1/staff/registrations/rejected'>['items'][number];
export type MasterKind = 'country-restrictions' | 'prohibited-goods' | 'product-categories';
export interface MasterRow {id:string;version:number;name?:string;code?:string;parent_id?:string|null;is_active?:boolean;sort_order?:number;country_id?:string;restriction_type?:string;reason?:string;revoked_at?:string|null;effective_to?:string|null}
export interface MasterEdit {id?:string;version?:number;name:string;active:boolean;reason:string}
export interface ShareholderCandidate {id:string;display_name:string|null;shareholder_status:string;version:number;eligible:boolean}
export interface ShareholderReview {financialRulesReady?:boolean;standInBps?:number|null;standInCents?:Cents|null;independentApprover?:boolean;shareholderListing?:boolean;managerShareholder?:boolean;buyerPartyId:string|null;buyerName:string|null;buyerEligible:boolean;waiverRequested:boolean;version:number;canSelectBuyer:boolean;canAuthorizeWaiver:boolean;candidates:{id:string;display_name:string|null}[];hasMore:boolean;financialExecutionEnabled:boolean}
export const api = {
  shareholders:(offset:number)=>request<ReadResponse<'/api/v1/staff/shareholder-candidates'>>('GET',`/api/v1/staff/shareholder-candidates?offset=${offset}`),
  setShareholder:(id:string,version:number,active:boolean,reason:string)=>request<paths['/api/v1/staff/shareholders/{id}']['patch']['responses'][200]['content']['application/json']>('PATCH',`/api/v1/staff/shareholders/${id}`,{version,active,reason}),
  shareholderReview:(id:string)=>request<ReadResponse<'/api/v1/staff/listing-reviews/{id}/shareholder'>>('GET',`/api/v1/staff/listing-reviews/${id}/shareholder`),
  saveShareholderReview:(id:string,body:PostBody<'/api/v1/staff/listing-reviews/{id}/shareholder'>)=>request<PostResponse<'/api/v1/staff/listing-reviews/{id}/shareholder'>>('POST',`/api/v1/staff/listing-reviews/${id}/shareholder`,body),
  masterData: (kind:MasterKind,offset:number) => request<ReadResponse<'/api/v1/staff/master-data/{kind}'>>('GET',`/api/v1/staff/master-data/${kind}?offset=${offset}`),
  saveGoods: (body:PostBody<'/api/v1/staff/master-data/prohibited-goods'>):Promise<MasterRow> => request<PostResponse<'/api/v1/staff/master-data/prohibited-goods'>>('POST','/api/v1/staff/master-data/prohibited-goods',body),
  saveCategory: (body:PostBody<'/api/v1/staff/master-data/{kind}/categories'>):Promise<MasterRow> => request<PostResponse<'/api/v1/staff/master-data/{kind}/categories'>>('POST','/api/v1/staff/master-data/product-categories/categories',body),
  blockCountry: (body:PostBody<'/api/v1/staff/master-data/country-restrictions'>):Promise<MasterRow> => request<PostResponse<'/api/v1/staff/master-data/country-restrictions'>>('POST','/api/v1/staff/master-data/country-restrictions',body),
  revokeCountry: (id:string,version:number,reason:string):Promise<MasterRow> => request<PostResponse<'/api/v1/staff/master-data/country-restrictions/{id}/revoke'>>('POST',`/api/v1/staff/master-data/country-restrictions/${id}/revoke`,{version,reason}),
  saveDefaultExposure: (version:number,exposureLimitCents:string,reason:string) => request<ExposureResponse>('PATCH','/api/v1/staff/settings/manager-default-exposure',{version,exposureLimitCents,reason}),
  rejectedRegistrations: () => request<ReadResponse<'/api/v1/staff/registrations/rejected'>>('GET','/api/v1/staff/registrations/rejected'),
  reopenRegistration: (id:string,version:number,reason:string) => request<PostResponse<'/api/v1/staff/registrations/{id}/reopen'>>('POST',`/api/v1/staff/registrations/${id}/reopen`,{version,reason}),
  me: () => request<Me>('GET', '/api/v1/me'),

  approvals: () => request<ReadResponse<'/api/v1/staff/approvals'>>('GET', '/api/v1/staff/approvals'),
  eligibleReviewers: (id: string) => request<ReadResponse<'/api/v1/staff/approvals/{id}/reviewers'>>('GET', `/api/v1/staff/approvals/${id}/reviewers`),
  assign: (id: string, version: number, assigneeId: string, reason?: string) =>
    request<PostResponse<'/api/v1/staff/approvals/{id}/actions'>>('POST', `/api/v1/staff/approvals/${id}/actions`, {
      action: 'assign',
      assigneeId,
      version,
      ...(reason ? {reason} : {}),
    }),
  unassign: (id: string, version: number) =>
    request<PostResponse<'/api/v1/staff/approvals/{id}/actions'>>('POST', `/api/v1/staff/approvals/${id}/actions`, {
      action: 'unassign',
      version,
    }),

  countries: () => request<ReadResponse<'/api/v1/meta/countries'>>('GET', '/api/v1/meta/countries'),
  categories: () => request<ReadResponse<'/api/v1/meta/categories'>>('GET', '/api/v1/meta/categories'),
  settings: () => request<{ items: Setting[] }>('GET', '/api/v1/staff/settings'),

  kycReview: (id: string) => request<KycReview>('GET', `/api/v1/staff/kyc/${id}`),
  kycCheck: (
    id: string,
    body: PostBody<'/api/v1/staff/kyc/{id}/checks'>,
  ) => request<PostResponse<'/api/v1/staff/kyc/{id}/checks'>>('POST', `/api/v1/staff/kyc/${id}/checks`, body),
  kycDecision: (id: string, body: PostBody<'/api/v1/staff/kyc/{id}/decision'>) => request<PostResponse<'/api/v1/staff/kyc/{id}/decision'>>('POST', `/api/v1/staff/kyc/${id}/decision`, body),
  kycDocument: (id: string, documentId: string) =>
    requestBlob(`/api/v1/staff/kyc/${id}/documents/${documentId}`),

  managerApplication: (id: string) =>
    request<DealBrokerRegistration>('GET', `/api/v1/staff/manager-applications/${id}`),
  managerDecision: (id: string, body: PostBody<'/api/v1/staff/manager-applications/{id}/decision'>) =>
    request<PostResponse<'/api/v1/staff/manager-applications/{id}/decision'>>('POST', `/api/v1/staff/manager-applications/${id}/decision`, body),
  managerDocument: (id: string, documentId: string) =>
    requestBlob(`/api/v1/staff/manager-applications/${id}/documents/${documentId}`),

  staffListings: () => request<{ items: StaffListing[] }>('GET', '/api/v1/staff/listings'),
  staffListing: (id: string) => request<ListingDetail>('GET', `/api/v1/staff/listings/${id}`),

  listingEvidence: (id:string,documentId:string) => requestBlob(`/api/v1/staff/listing-reviews/${id}/documents/${documentId}`),
  listingReview: (id: string) => request<ListingReview>('GET', `/api/v1/staff/listing-reviews/${id}`),
  listingAssessment: (
    id: string,
    body: { version: number; marketPriceCents: Cents; assessment: string; outcome: AssessmentOutcome },
  ) => request<unknown>('POST', `/api/v1/staff/listing-reviews/${id}/assessment`, body),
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
