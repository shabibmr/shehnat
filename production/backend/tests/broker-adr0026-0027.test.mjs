import test from 'node:test';
import assert from 'node:assert/strict';
import {buildApp} from '../dist/app.js';
import {planTotals} from '../dist/listings.js';

const cfg = {
  port: 0,
  databaseUrl: 'postgres://unused:unused@127.0.0.1:5432/unused',
  jwksUrl: 'https://example.invalid/.well-known/jwks.json',
  issuer: 'https://example.invalid',
  audience: 'shehnat',
  swagger: false,
  trustProxyHops: 0,
  requireStaffMfa: false,
};

const uuidA = '00000000-0000-4000-8000-000000000001';
const uuidB = '00000000-0000-4000-8000-000000000002';
const uuidC = '00000000-0000-4000-8000-000000000003';
const uuidListing = '00000000-0000-4000-8000-000000000099';

const fiveSteps = [1, 2, 3, 4, 5].map((stageNo) => ({
  name: `Stage ${stageNo} step`,
  ownerKind: 'manager',
  durationDays: 2,
  costCents: '1000',
  stageNo,
  verificationRequired: true,
  requiredDocuments: [],
}));

test('planTotals enforces singleContainer constraint (ADR 0027)', () => {
  const valid = planTotals({
    singleContainer: true,
    minimumInvestmentCents: '10000',
    shipments: [{
      name: 'Container 1',
      startDays: 0,
      goodsCostCents: '120000',
      saleCents: '160000',
      items: [{description: 'Black Pepper', quantity: '10', unit: 'MT'}],
      steps: fiveSteps,
    }],
  });
  assert.equal(valid.target, '125000');
  assert.equal(valid.sale, '160000');
  assert.equal(valid.cycle, 10);

  // Reject non-zero startDays in singleContainer mode.
  assert.throws(() => planTotals({
    singleContainer: true,
    minimumInvestmentCents: '10000',
    shipments: [{
      name: 'Container 1',
      startDays: 3,
      goodsCostCents: '120000',
      saleCents: '160000',
      items: [{description: 'Black Pepper', quantity: '10', unit: 'MT'}],
      steps: fiveSteps,
    }],
  }), (err) => err.statusCode === 422 && err.code === 'single_container_constraint');

  // Reject multiple items in singleContainer mode.
  assert.throws(() => planTotals({
    singleContainer: true,
    minimumInvestmentCents: '10000',
    shipments: [{
      name: 'Container 1',
      startDays: 0,
      goodsCostCents: '120000',
      saleCents: '160000',
      items: [
        {description: 'Item A', quantity: '5', unit: 'MT'},
        {description: 'Item B', quantity: '5', unit: 'MT'},
      ],
      steps: fiveSteps,
    }],
  }), (err) => err.statusCode === 422 && err.code === 'single_container_constraint');
});

test('broker backend routes enforce schema validation and return eligibility', async () => {
  const actorRow = {
    id: uuidA,
    account_type: 'customer',
    party_id: uuidB,
    permissions: ['listing.create', 'profile.own'],
  };

  const pool = {
    async query(sql) {
      if (sql.includes('FROM users u')) return {rowCount: 1, rows: [actorRow]};
      if (sql.includes('FROM manager_profiles')) return {rowCount: 1, rows: [{trading_name: 'Spice Trade Co', version: 1}]};
      if (sql.includes('FROM party_roles')) return {rowCount: 1, rows: [{status: 'active'}]};
      if (sql.includes('broker_submission_eligibility')) {
        return {
          rowCount: 1,
          rows: [{
            result: {
              canSubmitListing: true,
              blockingReasons: [],
              restrictionTypes: [],
              walletAvailableCents: '500000',
              fundingModel: 'wallet_backed_contribution',
              isEquityShareholder: false,
            },
          }],
        };
      }
      if (sql.includes('listing_route_step_suggestion')) {
        return {
          rowCount: 1,
          rows: [{result: {source: 'default_export_template', templateName: 'Usual Steps for Export of Products', steps: fiveSteps}}],
        };
      }
      if (sql.includes('investor_listing_documents')) {
        return {rowCount: 1, rows: [{result: {items: []}}]};
      }
      if (sql.includes('SELECT count(*)::int AS total FROM listings')) {
        return {rowCount: 1, rows: [{total: 0}]};
      }
      if (sql.includes('FROM listings l LEFT JOIN listing_versions')) {
        return {rowCount: 0, rows: []};
      }
      return {rowCount: 0, rows: []};
    },
    async connect() {
      return {
        query: async () => ({rowCount: 0, rows: []}),
        release() {},
      };
    },
  };

  const verify = async () => ({issuer: cfg.issuer, subject: 'sub-1', email: 'b@example.com', emailVerified: true});
  const app = await buildApp(cfg, pool, verify);
  const auth = {authorization: 'Bearer fake.jwt.token'};

  // Manager profile includes ADR 0026 eligibility.
  const profileRes = await app.inject({method: 'GET', url: '/api/v1/me/manager-profile', headers: auth});
  assert.equal(profileRes.statusCode, 200);
  const profileBody = profileRes.json();
  assert.equal(profileBody.eligibility.fundingModel, 'wallet_backed_contribution');
  assert.equal(profileBody.eligibility.walletAvailableCents, '500000');

  // Listings pagination works.
  const listRes = await app.inject({method: 'GET', url: '/api/v1/me/listings?limit=20&offset=0', headers: auth});
  assert.equal(listRes.statusCode, 200);
  assert.equal(listRes.json().limit, 20);
  assert.equal(listRes.json().total, 0);

  // Route step suggestion returns default template.
  const sugRes = await app.inject({
    method: 'GET',
    url: `/api/v1/me/listings/step-template-suggestion?categoryId=${uuidA}&originCountryId=${uuidB}&destinationCountryId=${uuidC}`,
    headers: auth,
  });
  assert.equal(sugRes.statusCode, 200);
  assert.equal(sugRes.json().source, 'default_export_template');

  // Stage dates reject invalid stage key 7.
  const badStageRes = await app.inject({
    method: 'PUT',
    url: `/api/v1/me/listings/${uuidListing}/stage-dates`,
    headers: auth,
    payload: {version: 1, estimatedStageDates: {'7': '2027-01-10'}},
  });
  assert.equal(badStageRes.statusCode, 400);

  // Documents reject invalid purpose.
  const badDocRes = await app.inject({
    method: 'POST',
    url: `/api/v1/me/listings/${uuidListing}/documents`,
    headers: auth,
    payload: {version: 1, documentVersionId: uuidA, purpose: 'arbitrary_unknown', investorVisible: true},
  });
  assert.equal(badDocRes.statusCode, 400);

  // Draft delete requires version query param.
  const badDelRes = await app.inject({method: 'DELETE', url: `/api/v1/me/listings/${uuidListing}`, headers: auth});
  assert.equal(badDelRes.statusCode, 400);

  // Investor listing documents endpoint responds.
  const invDocRes = await app.inject({method: 'GET', url: `/api/v1/listings/${uuidListing}/documents`, headers: auth});
  assert.equal(invDocRes.statusCode, 200);
  assert.deepEqual(invDocRes.json().items, []);

  await app.close();
});
