// Typed wrappers for the staff endpoints. Prefer generated response types
// where the backend contract is complete; remaining hand-written contracts
// are tracked in ADM-010.
import { request, requestBlob } from './client';
import type { paths } from './schema';

type ReadPath = '/api/v1/me' | '/api/v1/staff/approvals' |
  '/api/v1/staff/approvals/{id}/reviewers' | '/api/v1/meta/countries' |
  '/api/v1/meta/categories' | '/api/v1/staff/registrations/rejected' |
  '/api/v1/staff/master-data/{kind}' | '/api/v1/staff/master-data/products' | '/api/v1/staff/master-data/units' | '/api/v1/staff/master-data/ports' | '/api/v1/staff/master-data/countries' | '/api/v1/staff/master-data/currencies' | '/api/v1/staff/shareholder-candidates' |
  '/api/v1/staff/listing-reviews/{id}/shareholder' | '/api/v1/staff/kyc/{id}' |
  '/api/v1/staff/manager-applications/{id}' | '/api/v1/staff/listings' | '/api/v1/staff/listing-reviews/{id}';
type ReadResponse<P extends ReadPath> = paths[P]['get']['responses'][200]['content']['application/json'];
type PostPath = '/api/v1/staff/approvals/{id}/actions' | '/api/v1/staff/registrations/{id}/reopen' |
  '/api/v1/staff/kyc/{id}/checks' | '/api/v1/staff/kyc/{id}/decision' |
  '/api/v1/staff/manager-applications/{id}/decision' |
  '/api/v1/staff/listing-reviews/{id}/shareholder' | '/api/v1/staff/shareholders/{id}/capital' | '/api/v1/staff/master-data/{kind}/categories' |
  '/api/v1/staff/master-data/products' | '/api/v1/staff/master-data/units' | '/api/v1/staff/master-data/ports' | '/api/v1/staff/master-data/countries' | '/api/v1/staff/master-data/currencies' | '/api/v1/staff/master-data/prohibited-goods' | '/api/v1/staff/master-data/country-restrictions' |
  '/api/v1/staff/master-data/country-restrictions/{id}/revoke' |
  '/api/v1/staff/listing-reviews/{id}/assessment' | '/api/v1/staff/listing-reviews/{id}/decision';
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

export type KycReview = ReadResponse<'/api/v1/staff/kyc/{id}'>;
export type KycDocument = KycReview['documents'][number];
export type KycCheck = KycReview['checks'][number];
// Submitted snapshots are historical extensible data. Consumers must narrow
// individual fields at runtime rather than assuming the current form schema.
export type KycSubmission = KycReview['submission'];
export type DealBrokerRegistration = ReadResponse<'/api/v1/staff/manager-applications/{id}'>;
export type StaffListing = ReadResponse<'/api/v1/staff/listings'>['items'][number];
export type ListingReview = ReadResponse<'/api/v1/staff/listing-reviews/{id}'>;
export type ListingEvidence = ListingReview['documents'][number];
export type MarketAssessment = ListingReview['assessments'][number];

export type Country = ReadResponse<'/api/v1/meta/countries'>['items'][number];

export type Category = ReadResponse<'/api/v1/meta/categories'>['items'][number];

type SettingsResponse=paths['/api/v1/staff/settings']['get']['responses'][200]['content']['application/json'];
export type Setting=SettingsResponse['items'][number];

export type AssessmentOutcome = 'acceptable' | 'unacceptable' | 'review';

// Preserve nullable approved plans and historical snapshots from the generated transport contract.
export type ListingDetail=paths['/api/v1/staff/listings/{id}']['get']['responses'][200]['content']['application/json'];
export type ListingPlan=NonNullable<ListingDetail['plan']>;
export type Shipment=NonNullable<ListingDetail['shipments']>[number];
export type ShipmentStep=Shipment['steps'][number];

export type DecisionAction = 'approve' | 'reject' | 'return';

export interface Decision {
  version: number;
  action: DecisionAction;
  reason?: string;
}

export type RejectedRegistration = ReadResponse<'/api/v1/staff/registrations/rejected'>['items'][number];
export type CategoryKind = 'product-categories' | 'expense-categories';
export type MasterKind = 'country-restrictions' | 'prohibited-goods' | CategoryKind;
export type MasterRow = ReadResponse<'/api/v1/staff/master-data/{kind}'>['items'][number];
export type Product = ReadResponse<'/api/v1/staff/master-data/products'>['items'][number];
export type ProductSave = PostBody<'/api/v1/staff/master-data/products'>;
export type Unit = ReadResponse<'/api/v1/staff/master-data/units'>['items'][number];
export type UnitSave = PostBody<'/api/v1/staff/master-data/units'>;
export type Port = ReadResponse<'/api/v1/staff/master-data/ports'>['items'][number];
export type PortSave = PostBody<'/api/v1/staff/master-data/ports'>;
export type CountryMaster = ReadResponse<'/api/v1/staff/master-data/countries'>['items'][number];
export type CountrySave = PostBody<'/api/v1/staff/master-data/countries'>;
export type Currency = ReadResponse<'/api/v1/staff/master-data/currencies'>['items'][number];
export type CurrencySave = PostBody<'/api/v1/staff/master-data/currencies'>;
export interface MasterEdit {id?:string;version?:number;name:string;active:boolean;reason:string}
export type ShareholderCandidate = ReadResponse<'/api/v1/staff/shareholder-candidates'>['items'][number];
export type ShareholderReview = ReadResponse<'/api/v1/staff/listing-reviews/{id}/shareholder'>;
export const api = {
  managementOverview:()=>request<paths['/api/v1/staff/reports/management-overview']['get']['responses'][200]['content']['application/json']>('GET','/api/v1/staff/reports/management-overview'),
  shareholders:(offset:number)=>request<ReadResponse<'/api/v1/staff/shareholder-candidates'>>('GET',`/api/v1/staff/shareholder-candidates?offset=${offset}`),
  setShareholder:(id:string,version:number,active:boolean,reason:string)=>request<paths['/api/v1/staff/shareholders/{id}']['patch']['responses'][200]['content']['application/json']>('PATCH',`/api/v1/staff/shareholders/${id}`,{version,active,reason}),
  recordEquityCapital:(id:string,body:PostBody<'/api/v1/staff/shareholders/{id}/capital'>)=>request<PostResponse<'/api/v1/staff/shareholders/{id}/capital'>>('POST',`/api/v1/staff/shareholders/${id}/capital`,body),
  shareholderReview:(id:string)=>request<ReadResponse<'/api/v1/staff/listing-reviews/{id}/shareholder'>>('GET',`/api/v1/staff/listing-reviews/${id}/shareholder`),
  saveShareholderReview:(id:string,body:PostBody<'/api/v1/staff/listing-reviews/{id}/shareholder'>)=>request<PostResponse<'/api/v1/staff/listing-reviews/{id}/shareholder'>>('POST',`/api/v1/staff/listing-reviews/${id}/shareholder`,body),
  masterData: (kind:MasterKind,offset:number) => request<ReadResponse<'/api/v1/staff/master-data/{kind}'>>('GET',`/api/v1/staff/master-data/${kind}?offset=${offset}`),
  products: (q:string,categoryId:string,offset:number) => request<ReadResponse<'/api/v1/staff/master-data/products'>>('GET',`/api/v1/staff/master-data/products?${new URLSearchParams({offset:String(offset),...(q?{q}:{}),...(categoryId?{categoryId}:{})})}`),
  units: () => request<ReadResponse<'/api/v1/staff/master-data/units'>>('GET','/api/v1/staff/master-data/units'),
  saveUnit: (body:UnitSave) => request<PostResponse<'/api/v1/staff/master-data/units'>>('POST','/api/v1/staff/master-data/units',body),
  countryMasters: () => request<ReadResponse<'/api/v1/staff/master-data/countries'>>('GET','/api/v1/staff/master-data/countries'),
  saveCountry: (body:CountrySave) => request<PostResponse<'/api/v1/staff/master-data/countries'>>('POST','/api/v1/staff/master-data/countries',body),
  currencies: () => request<ReadResponse<'/api/v1/staff/master-data/currencies'>>('GET','/api/v1/staff/master-data/currencies'),
  saveCurrency: (body:CurrencySave) => request<PostResponse<'/api/v1/staff/master-data/currencies'>>('POST','/api/v1/staff/master-data/currencies',body),
  ports: () => request<ReadResponse<'/api/v1/staff/master-data/ports'>>('GET','/api/v1/staff/master-data/ports'),
  savePort: (body:PortSave) => request<PostResponse<'/api/v1/staff/master-data/ports'>>('POST','/api/v1/staff/master-data/ports',body),
  saveProduct: (body:ProductSave) => request<PostResponse<'/api/v1/staff/master-data/products'>>('POST','/api/v1/staff/master-data/products',body),
  saveGoods: (body:PostBody<'/api/v1/staff/master-data/prohibited-goods'>):Promise<MasterRow> => request<PostResponse<'/api/v1/staff/master-data/prohibited-goods'>>('POST','/api/v1/staff/master-data/prohibited-goods',body),
  saveCategory: (body:PostBody<'/api/v1/staff/master-data/{kind}/categories'>,kind:CategoryKind='product-categories'):Promise<MasterRow> => request<PostResponse<'/api/v1/staff/master-data/{kind}/categories'>>('POST',`/api/v1/staff/master-data/${kind}/categories`,body),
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
  settings: () => request<SettingsResponse>('GET', '/api/v1/staff/settings'),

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

  staffListings: () => request<ReadResponse<'/api/v1/staff/listings'>>('GET', '/api/v1/staff/listings'),
  staffListing: (id: string) => request<ListingDetail>('GET', `/api/v1/staff/listings/${id}`),

  listingEvidence: (id:string,documentId:string) => requestBlob(`/api/v1/staff/listing-reviews/${id}/documents/${documentId}`),
  listingReview: (id: string) => request<ListingReview>('GET', `/api/v1/staff/listing-reviews/${id}`),
  listingAssessment: (
    id: string,
    body: PostBody<'/api/v1/staff/listing-reviews/{id}/assessment'>,
  ) => request<PostResponse<'/api/v1/staff/listing-reviews/{id}/assessment'>>('POST', `/api/v1/staff/listing-reviews/${id}/assessment`, body),
  listingDecision: (id: string, body: PostBody<'/api/v1/staff/listing-reviews/{id}/decision'>) =>
    request<PostResponse<'/api/v1/staff/listing-reviews/{id}/decision'>>('POST', `/api/v1/staff/listing-reviews/${id}/decision`, body),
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
    case 'kyc_renewal':
      return `/kyc/${r.id}`;
    case 'manager_registration':
      return `/deal-broker-registrations/${r.id}`;
    case 'listing_review':
      return `/listing-reviews/${r.id}`;
    default:
      return null; // not handled in the Admin yet
  }
}
