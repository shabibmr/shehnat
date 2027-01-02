// Thin fetch client for the production backend (/api/v1). The backend returns
// errors as { code, requestId }; ApiError carries both so screens can show them.

export class ApiError extends Error {
  constructor(
    public status: number,
    public code: string,
    public requestId?: string,
  ) {
    super(code);
  }
}

type TokenProvider = () => Promise<string | null>;
let tokenProvider: TokenProvider = async () => null;

export function setTokenProvider(fn: TokenProvider): void {
  tokenProvider = fn;
}

// Lets the auth layer react when the backend says the session is over.
let onUnauthorized: (code: string) => void = () => {};
let sessionEpoch = 0;
export function invalidateApiSession(): void { sessionEpoch++; }
// Bind multi-step UI actions to the session in which they started. A file read
// or another local await may finish before the next HTTP request even begins.
export function captureApiSession(): () => void {
  const epoch=sessionEpoch;
  return () => { if (epoch!==sessionEpoch) throw new ApiError(401,'session_changed'); };
}
export function setUnauthorizedHandler(fn: (code: string) => void): void {
  onUnauthorized = fn;
}

async function send(method: string, path: string, body?: unknown, idempotencyKey?: string): Promise<Response> {
  const epoch = sessionEpoch;
  const token = await tokenProvider();
  if (epoch !== sessionEpoch) throw new ApiError(401, 'session_changed');
  const headers: Record<string, string> = {};
  if (token) headers.Authorization = `Bearer ${token}`;
  if (idempotencyKey !== undefined) {
    if (method !== 'POST' || !/^[A-Za-z0-9_.:-]{1,100}$/.test(idempotencyKey)) throw new ApiError(400, 'invalid_idempotency_key');
    headers['Idempotency-Key'] = idempotencyKey;
  }
  if (body !== undefined) headers['Content-Type'] = 'application/json';
  const res = await fetch(path, {
    method,
    headers,
    body: body === undefined ? undefined : JSON.stringify(body),
    cache: 'no-store',
    credentials: 'omit',
  });
  if (epoch !== sessionEpoch) throw new ApiError(401, 'session_changed');
  if (!res.ok) {
    let code = `http_${res.status}`;
    let requestId = safeRequestId(res.headers.get('X-Request-ID'));
    try {
      const j = (await res.json()) as { code?: string; requestId?: string };
      if (typeof j.code === 'string' && /^[a-z][a-z0-9_]{0,79}$/.test(j.code)) code = j.code;
      requestId = requestId ?? safeRequestId(j.requestId);
    } catch {
      /* body was not JSON */
    }
    if (epoch !== sessionEpoch) throw new ApiError(401, 'session_changed');
    if (res.status === 401 || (res.status === 403 && ['account_not_active','staff_mfa_required','staff_required'].includes(code))) onUnauthorized(code);
    throw new ApiError(res.status, code, requestId);
  }
  return res;
}

export async function request<T>(method: string, path: string, body?: unknown, idempotencyKey?: string): Promise<T> {
  const epoch = sessionEpoch;
  const res = await send(method, path, body, idempotencyKey);
  if (res.status === 204) {
    if (epoch !== sessionEpoch) throw new ApiError(401, 'session_changed');
    return undefined as T;
  }
  const data: unknown = await res.json();
  // A response body may finish after sign-out or a different staff sign-in.
  if (epoch !== sessionEpoch) throw new ApiError(401, 'session_changed');
  return data as T;
}

export async function requestBlob(path: string): Promise<Blob> {
  const epoch = sessionEpoch;
  const res = await send('GET', path);
  const blob = await res.blob();
  if (epoch !== sessionEpoch) throw new ApiError(401, 'session_changed');
  return blob;
}

// Support references must be bounded identifiers, never arbitrary server text.
export function safeRequestId(value: unknown): string | undefined {
  return typeof value === 'string' && /^[A-Za-z0-9_.:-]{1,100}$/.test(value) ? value : undefined;
}

export function supportReport(error: unknown): string {
  if (!(error instanceof ApiError)) return 'SHEHNAT Admin — connection or client error (no server reference).';
  const id = safeRequestId(error.requestId);
  const status = Number.isInteger(error.status) && error.status >= 100 && error.status <= 599 ? error.status : 'unknown';
  return `SHEHNAT Admin — HTTP ${status}${id ? `; request ID: ${id}` : '; no server reference'}`;
}

// Plain-language messages for codes the backend is known to return.
const messages: Record<string, string> = {
  authentication_required: 'Your session has ended. Sign in again.',
  invalid_token: 'Your session has ended. Sign in again.',
  account_not_active: 'This account is not active on Shehnat.',
  staff_mfa_required: 'Sign in again and verify your staff authenticator.',
  staff_required: 'This page is for staff accounts only.',
  forbidden: 'You do not have permission to do this.',
  assigned_reviewer_required: 'Assign this review to yourself before acting on it.',
  stale_version: 'Someone else changed this record. Reload and try again.',
  duplicate_master: 'A record with the same code or name already exists.',
  invalid_category: 'Choose an active category.',
  port_country_mismatch: 'The port code must start with the two letters of the chosen country.',
  invalid_unit: 'Choose an active unit.',
  active_children: 'This category still has active products or subcategories.',
  stale_review: 'This review is out of date. Reload and try again.',
  review_command_busy: 'Another change to this review is still being reconciled. Wait for it to finish.',
  assignment_rejected: 'This assignment is not allowed by the approval workflow.',
  invalid_assignment: 'The assignment request was incomplete.',
  not_found: 'This record was not found, or it is no longer waiting for review.',
  invalid_request: 'Some of the information sent was not accepted.',
  export_too_large: 'This is more than 1,000 rows. Narrow the filters or dates, then export again.',
  export_changed: 'The list changed while it was being exported. Export it again.',
  invalid_history_cursor: 'This history page is unavailable. Return to the latest history and try again.',
  sanctions_lookup_reference_required: 'Enter a reference for the manual sanctions lookup.',
  compliance_checks_required: 'Record a current passing identity, address and manual sanctions check before approving.',
  independent_approval_required: 'A different staff member must approve or reject this entry.',
  owner_approval_required: 'USD 10,000 and above must be approved by the owner.',
  duplicate_bank_reference: 'This bank reference is already recorded for that receiving account.',
  topup_not_reversible: 'This entry cannot be reversed again.',
  insufficient_wallet_funds: 'The Wallet no longer holds this amount. Take it to the owner; nothing is recovered automatically.',
  stale_topup: 'This entry changed. Reload and check it again.',
  party_restricted: 'This party has a restriction that blocks deposits.',
  invalid_receiving_account: 'That receiving account is not active.',
  invalid_topup_proof: 'Attach the proof again.',
  financial_execution_disabled: 'This money action is switched off.',
  payout_claimed_by_another: 'Another staff member has claimed this payout.',
  stale_withdrawal: 'This withdrawal changed. Reload and check it again.',
  destination_changed: 'The destination bank account changed. Do not send money; reject the withdrawal instead.',
  invalid_payout_proof: 'Attach the proof again.',
  stale_bank_account: 'This bank account changed. Reload and check it again.',
  bank_country_restricted: 'Banking in this country is restricted.',
  invalid_bank_proof: 'The proof document is missing or no longer valid.',
  party_not_eligible: 'This party is not currently eligible for this action.',
  id_expired: 'The investor’s ID has expired. They must renew KYC before investing.',
  investment_restricted: 'This investor has a restriction that blocks investing.',
  deal_not_open: 'This deal is not open for investment now.',
  deal_terms_changed: 'The deal terms changed after this was recorded. Reject it and get a new consent.',
  own_deal: 'A Deal Broker cannot invest in their own deal as an investor.',
  amount_outside_limits: 'The amount is below the minimum or above what is left in the deal.',
  wallet_too_low: 'The Wallet does not hold this amount.',
  invalid_investment_consent: 'The consent file was not accepted or is already used. Attach it again.',
  consent_confirmation_required: 'Confirm that you checked the signed consent.',
  email_in_use: 'An account with this email already exists. Look for it in the Investor directory; an existing account can be registered as a Deal Broker from its page.',
  registration_exists: 'This person already has a Deal Broker registration.',
  registration_closed: 'This registration is not open for changes. Reload to see why.',
  manager_not_eligible: 'This person cannot be registered yet: the identity check must be approved, with no restriction or earlier Deal Broker role.',
  country_restricted: 'Registration is not allowed for this country.',
  manager_workflow_unavailable: 'The Deal Broker approval workflow is not published, so nothing can be submitted.',
  broker_documents_required: 'A document is missing or no longer valid. Upload it again.',
  kyc_preparation_closed: 'KYC cannot be prepared for this investor right now. Reload to see why.',
  kyc_eligibility_failed: 'These details are not eligible: check the age (18 or over) and the countries.',
  document_storage_unavailable: 'Document storage is not available. The file was not saved.',
  unsafe_document: 'The virus scan refused this file. It was not saved.',
  scanner_unavailable: 'The virus scanner is not available. The file was not saved.',
  file_signature_mismatch: 'The file content does not match its type. Choose a real PDF, JPEG or PNG.',
  session_changed: 'Your staff session changed. Reload and try again.',
  staff_management_blocked: 'This staff change is blocked. Resolve pending assignments or role requirements first.',
  payout_already_proposed: 'This payout is already proposed.',
  payout_changed: 'The deal changed. Check the payout again before you act.',
  payout_not_ready: 'This payout is not ready yet.',
  payout_disabled: 'Payouts are switched off.',
  username_taken: 'That username is already in use. Choose another.',
  role_name_taken: 'Another role already has that name. Choose another.',
  manage_staff_conflict: 'Manage staff cannot be combined with approving, bank, Treasury or Shipment access. Nothing was saved.',
  role_in_use: 'Staff still hold this role. Revoke it from them before turning it off.',
  role_has_pending_reviews: 'This change would leave pending reviews that their assignee can no longer decide. Reassign them first.',
  weak_password: 'The sign-in service refused this password. Choose a stronger one.',
  staff_login_unavailable: 'The sign-in service did not accept this. The password was not set; try again, or ask the operator to check the staff login setup.',
  broker_lifecycle_blocked: 'This Deal Broker change is blocked by current commitments or eligibility requirements.',
  audit_export_too_large: 'The audit interval contains more than 1,000 events. Narrow the date range or filters and try again.',
  rate_limited: 'Too many requests. Wait a minute and try again.',
  internal_error: 'Something went wrong on the server.',
};

/** The message for a code the server returned inside a normal answer, such as why an action is blocked. */
export const codeMessage = (code: string): string => (Object.hasOwn(messages, code) ? messages[code]! : 'The server refused this.');

export function errorMessage(e: unknown): string {
  if (e instanceof ApiError) {
    const base = Object.hasOwn(messages, e.code) ? messages[e.code]! : 'The request failed.';
    const id = safeRequestId(e.requestId);
    return id ? `${base} Reference: ${id}` : base;
  }
  return 'The server could not be reached.';
}
