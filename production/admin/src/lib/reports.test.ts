import { afterEach, expect, it, vi } from 'vitest';
import { auditReport, bankAccountsReport, brokerHubReport, dealBrokersReport, investorProfileReport, investorTransactionsReport, listingReport, listingsReport, masterDataReport, reviewQueueReport, staffReport, treasuryQueuesReport } from './reports';
import { cellText, type Report } from './exportReport';

afterEach(() => vi.unstubAllGlobals());
const at = '2027-01-01T00:00:00Z', id = (n: number) => `00000000-0000-4000-8000-${String(n).padStart(12, '0')}`;
function serve(reply: (path: string, query: URLSearchParams) => unknown) {
  const calls: string[] = [];
  vi.stubGlobal('fetch', vi.fn(async (input: string) => {
    calls.push(input);
    const url = new URL(input, 'http://admin.test');
    return Response.json(reply(url.pathname, url.searchParams));
  }));
  return calls;
}
const table = (r: Report, title: string) => r.sections.find((s) => s.title === title)!.rows.map((row) => row.map(cellText));

it('exports every page of the transactions with the filters and the totals from the first page', async () => {
  const t = (n: number) => ({ transactionId: id(n), kind: n === 1 ? 'wallet_topup' : 'some_new_kind', postedAt: at, amountCents: n === 1 ? '500' : '-200', balanceAfterCents: '500', deal: n === 1 ? null : { id: id(9), number: 'L-9', name: 'Dates' } });
  const calls = serve((path, q) => path.endsWith('/wallet')
    ? { partyId: id(5), displayName: 'Zoë', partyNumber: 'P-5', walletBalanceCents: '300', heldCents: '0', asOf: at, requests: [], checks: [] }
    : { totals: { count: '2', inCents: '500', outCents: '200' }, items: [t(q.has('cursor') ? 2 : 1)], nextCursor: q.has('cursor') ? null : id(1) });
  const r = await investorTransactionsReport(id(5), 'from=2026-12-01&listing=' + id(9));
  expect(r.subject).toBe('Zoë (P-5)');
  expect(r.filters).toEqual([['From (UTC)', '2026-12-01'], ['To (UTC)', '1 Jan 2027, 00:00 UTC'], ['Type', 'All'], ['Deal', 'L-9']]);
  expect(table(r, 'Wallet transactions').map((x) => [x[1], x[2], x[4]])).toEqual([['Bank top-up', '—', 'USD 5.00'], ['Some new kind', 'L-9', '-USD 2.00']]);
  expect(calls.filter((c) => c.includes('/transactions')).every((c) => c.includes('from=2026-12-01'))).toBe(true);
});

it('leaves out what the role may not see, and says so', async () => {
  serve(() => ({ account: { partyId: id(5), partyNumber: 'P-5', displayName: 'Zoë', email: null, emailVerifiedAt: null, status: 'active', loginStatus: null, kycStatus: 'approved', kycVerifiedAt: null, idExpiryDate: null, roles: [{ role: 'manager', status: 'active' }], activeRestrictions: 0, preferredLanguage: null, createdAt: at }, identity: null, applications: null, documents: null, bankAccounts: null, money: null }));
  const r = await investorProfileReport(id(5));
  expect(r.sections.map((s) => s.title)).toEqual(['Account']);
  expect(r.note).toBe('Your role cannot see: money, identity, application history, documents, bank accounts.');
  expect(table(r, 'Account')).toContainEqual(['Roles', 'Deal Broker (active)']);
});

it('exports only the last four digits of a bank account', async () => {
  serve(() => ({ items: [{ id: id(1), partyNumber: 'P-1', partyName: 'A', bankName: 'B', bankCountry: 'AE', lastFour: '1234', status: 'pending', submittedAt: at, accountNumber: 'AE070331234567890123456' }], nextCursor: null }));
  const r = await bankAccountsReport('pending');
  expect(JSON.stringify(r)).toContain('1234');
  expect(JSON.stringify(r)).not.toContain('AE07');
});

it('says when a server list stops at 100 rows', async () => {
  const listing = (n: number) => ({ id: id(n), listing_number: `L-${n}`, status: 'in_review', version: 1, name: 'X', funding_target_cents: '100', expected_sale_cents: '200', cycle_days: 30, shareholder: { shareholderListing: false, managerShareholder: false, waiverRequested: false, financialExecutionEnabled: false } });
  let n = 99;
  serve(() => ({ items: Array.from({ length: n }, (_, i) => listing(i)) }));
  expect((await listingsReport()).note).toBeUndefined();
  n = 100;
  expect((await listingsReport()).note).toContain('there may be more');
});

it('reads later pages of a list that pages by position', async () => {
  const row = (n: number) => ({ id: id(n), code: `C${n}`, name: `Name ${n}`, parent_id: n === 101 ? id(1) : null, sort_order: n, is_active: true, version: 1 });
  const calls = serve((_, q) => (q.get('offset') === '100' ? { items: [row(101)], hasMore: false } : { items: Array.from({ length: 100 }, (_, i) => row(i + 1)), hasMore: true }));
  const r = await masterDataReport('product-categories');
  expect([calls.length, r.sections[0]!.rows.length, r.sections[0]!.rows[100]![2]]).toEqual([2, 101, 'Name 1']);
});

it('puts every Treasury queue in one file', async () => {
  serve((path) => ({ items: [], hasMore: false, path }));
  expect((await treasuryQueuesReport()).sections.map((s) => s.title)).toEqual(['Overdue funding', 'Funding requests', 'Withdrawals']);
});

it('never puts audit details in the file', () => {
  const item = { id: id(1), actor_id: id(2), actor_kind: 'user' as const, action: 'x', entity_type: 'y', entity_id: id(3), created_at: at, details: { secret: 'hidden' } };
  const r = auditReport({ from: '2026-12-01T00:00:00Z', to: '2026-12-02T00:00:00Z', action: '', entityType: '', entityId: '', actor: '' } as never, { exportId: id(4), exportedAt: at, count: 1, items: [item] } as never);
  expect(JSON.stringify(r)).not.toContain('hidden');
});

it('shows how staff sign in, never the hidden address behind a username', async () => {
  const row = (n: number, email: string, username: string | null) => ({ id: id(n), email, username, display_name: `S${n}`, status: 'active', version: 1, roles: ['reviewer', 'custom_1'], can_manage: true });
  const role = (n: number, code: string, name: string, system: boolean) => ({ id: id(n), code, name, system, active: true, version: 1, permissions: [], holders: 2, canEdit: !system, canAssign: true });
  serve((path) => (path.endsWith('/staff/roles')
    ? { items: [role(8, 'reviewer', 'reviewer', true), role(9, 'custom_1', 'Junior Reviewer', false)] }
    : { items: [row(1, 'a@example.invalid', null), row(2, 'amina@staff.shehnat.invalid', 'amina')], hasMore: false, nextCursor: null }));
  const r = await staffReport();
  expect(table(r, 'Staff accounts').map((x) => x[3])).toEqual(['Reviewer, Junior Reviewer', 'Reviewer, Junior Reviewer']);
  expect(table(r, 'Staff accounts').map((x) => x[1])).toEqual(['Google · a@example.invalid', 'amina']);
  expect(JSON.stringify(r)).not.toContain('staff.shehnat.invalid');
});

it('shows which goods lines come from the product list', async () => {
  const goods = (n: number, product_name: string | null) => ({ id: id(n), description: `Goods ${n}`, quantity: '2', unit: 'carton', product_id: product_name && id(9), product_name });
  serve((path) => (path.includes('/staff/listings/')
    ? { listing: { id: id(1), listing_number: 'L-1', status: 'in_review', created_at: at }, plan: null, shipments: [{ id: id(2), shipment_number: 1, name: 'One', steps: [], items: [goods(3, 'Dates · A'), goods(4, null)] }] }
    : { items: [] }));
  expect(table(await listingReport(id(1)), 'Goods')).toEqual([['1', 'Goods 3', 'Dates · A', '2', 'carton'], ['1', 'Goods 4', '—', '2', 'carton']]);
});

it('exports the Deal Brokers that match the filters, named like the list', async () => {
  const calls = serve(() => ({ items: [{ party_id: id(1), trading_name: null, exposure_limit_cents: '500', profile_version: 1, role_version: 1, role_status: 'active', party_number: 'P-1', display_name: 'Zoë', email: 'z@example.invalid', registration_country_id: id(7), kyc_status: 'approved', exposure_used_cents: '0', live_listing_count: 0, approved_at: null }], hasMore: false, nextCursor: null }));
  const r = await dealBrokersReport({ q: 'zo', status: 'active', kycStatus: '', countryId: id(7) }, 'Oman');
  expect(r.filters).toEqual([['Search', 'zo'], ['Role status', 'Active'], ['Registration country', 'Oman']]);
  expect(table(r, 'Deal Brokers')).toEqual([['Zoë', 'Active', 'USD 5.00', id(1)]]);
  expect(calls[0]).toContain('q=zo&status=active');
});

it('exports only Deal Broker requests from the broker approvals page', async () => {
  const calls = serve(() => ({ items: [], hasMore: false, nextCursor: null }));
  expect((await reviewQueueReport('', 'all', id(1), 'broker')).title).toBe('Pending broker approvals');
  expect((await reviewQueueReport('', 'all', id(1))).title).toBe('Review queue');
  expect(calls.map((c) => c.includes('scope=broker'))).toEqual([true, false]);
});

it('exports the Broker Hub tiles and never turns an unknown number into zero', async () => {
  serve(() => ({ asOf: at, brokers: { active: 2, suspended: 1, revoked: 0 }, pendingRegistrations: 3, pendingListingReviews: 0, listingsByStatus: { live: 4 },
    activeDeals: null, exposure: { limitCents: '500000', usedCents: '100' }, brokerContributionsCents: null, lateShipments: 1 }));
  const r = await brokerHubReport();
  expect(table(r, 'Funding and live deals').map((x) => x[1])).toEqual(['Unavailable', 'Unavailable', 'Unavailable', 'Unavailable']);
  expect(table(r, 'Deal Brokers by role status').map((x) => x[1])).toEqual(['2', '1', '0', 'USD 5,000.00', 'USD 1.00']);
});
