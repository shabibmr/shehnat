import assert from 'node:assert/strict';
import {test} from 'node:test';
import {
  renderReturnsReportCsv,
  renderReturnsReportPdf,
  renderTradesReportCsv,
  renderTradesReportPdf,
  summarizeReturns,
  summarizeTrades,
  validReportDay,
} from '../dist/investor-reports-export.js';

test('validReportDay enforces real UTC calendar dates', () => {
  assert.equal(validReportDay('2026-12-26'), true);
  assert.equal(validReportDay('2026-02-29'), false);
  assert.equal(validReportDay('0000-01-01'), false);
  assert.equal(validReportDay('2026-13-01'), false);
  assert.equal(validReportDay('not-a-date'), false);
});

test('returns CSV and PDF export exact cents and deterministic sha256', () => {
  const rows = [
    {
      allocation_id: 'alloc-1',
      listing_id: 'list-1',
      listing_version_id: 'ver-1',
      contribution_id: 'contrib-1',
      capital_cents: '5000',
      profit_loss_cents: '-101',
      payout_cents: '4899',
      posted_at: '2026-12-10T10:00:00Z',
    },
    {
      allocation_id: 'alloc-2',
      listing_id: 'list-2',
      listing_version_id: 'ver-2',
      contribution_id: 'contrib-2',
      capital_cents: '10000',
      profit_loss_cents: '2500',
      payout_cents: '12500',
      posted_at: '2026-12-15T12:00:00Z',
    },
  ];

  const summary = summarizeReturns(rows);
  assert.deepEqual(summary, {
    allocationCount: '2',
    capitalCents: '15000',
    profitLossCents: '2399',
    payoutCents: '17399',
  });

  const csv = renderReturnsReportCsv('2026-12-01', '2026-12-31', rows);
  assert.match(csv.sha256, /^[0-9a-f]{64}$/);
  assert.ok(csv.bytes.includes('15000'));
  assert.ok(csv.bytes.includes('2399'));
  assert.ok(csv.bytes.includes('17399'));

  const pdf = renderReturnsReportPdf('2026-12-01', '2026-12-31', rows);
  assert.equal(pdf.sha256, csv.sha256);
  const pdfText = pdf.bytes.toString('ascii');
  assert.ok(pdfText.startsWith('%PDF-1.4\n'));
  assert.ok(pdfText.includes('%%EOF'));
});

test('trades CSV neutralizes spreadsheet formulas and PDF renders cleanly', () => {
  const rows = [
    {
      id: 'list-1',
      status: 'live',
      name: '=HYPERLINK("https://evil.example")',
      listing_version_id: 'ver-1',
      stage: 2,
      contributed_cents: '25000',
      refunded_cents: '1000',
      contribution_count: 1,
      last_contribution_at: '2026-12-05T08:00:00Z',
    },
  ];

  const summary = summarizeTrades(rows);
  assert.deepEqual(summary, {
    holdingCount: '1',
    contributedCents: '25000',
    refundedCents: '1000',
  });

  const csv = renderTradesReportCsv('2026-12-01', '2026-12-31', rows);
  assert.ok(csv.bytes.includes("\"'=HYPERLINK"));
  const pdf = renderTradesReportPdf('2026-12-01', '2026-12-31', rows);
  assert.equal(pdf.sha256, csv.sha256);
  assert.ok(pdf.bytes.toString('ascii').startsWith('%PDF-1.4\n'));
});
