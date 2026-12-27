import {createHash} from 'node:crypto';

export type ReturnsReportRow = {
  allocation_id: string;
  listing_id: string;
  listing_version_id: string;
  contribution_id: string;
  capital_cents: string;
  profit_loss_cents: string;
  payout_cents: string;
  posted_at: string;
};

export type TradesReportRow = {
  id: string;
  status: string;
  name: string;
  listing_version_id: string;
  stage: number;
  contributed_cents: string;
  refunded_cents: string;
  contribution_count: string | number;
  last_contribution_at: string;
};

const INT_CENTS = /^(0|-?[1-9][0-9]*)$/;

export function validReportDay(v: string): boolean {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(v) || v.startsWith('0000')) return false;
  const parsed = new Date(`${v}T00:00:00Z`);
  return !Number.isNaN(parsed.valueOf()) && parsed.toISOString().slice(0, 10) === v;
}

function cell(value: string, numeric = false): string {
  if (numeric) {
    if (!INT_CENTS.test(value)) throw Error('invalid amount');
    return value;
  }
  const safe = /^[\s\uFEFF]*[=+\-@]|^[\t\r\n]/u.test(value) ? "'" + value : value;
  return '"' + safe.replace(/"/g, '""') + '"';
}

function visible(s: string): string {
  return Array.from(s, c => {
    const n = c.codePointAt(0)!;
    return n >= 32 && n <= 126 && c !== '\\' ? c : '\\u{' + n.toString(16) + '}';
  }).join('');
}

function literal(s: string): string {
  return '(' + s.replace(/[\\()]/g, '\\$&') + ')';
}

function buildPdf(lines: string[]): Buffer {
  const wrapped = lines.flatMap(line => line.match(/.{1,86}/g) ?? ['']);
  const sheets: string[][] = [];
  for (let i = 0; i < wrapped.length; i += 48) sheets.push(wrapped.slice(i, i + 48));
  if (sheets.length === 0) sheets.push(['']);
  const objects: string[] = [
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Count ' + sheets.length + ' /Kids [' + sheets.map((_, i) => (4 + i * 2) + ' 0 R').join(' ') + '] >>',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Courier >>',
  ];
  for (let i = 0; i < sheets.length; i++) {
    const page = 4 + i * 2;
    const stream = 'BT /F1 9 Tf 36 800 Td 15 TL\n'
      + sheets[i].map(line => literal(line) + ' Tj T*').join('\n')
      + '\n' + literal('Page ' + (i + 1) + ' / ' + sheets.length) + ' Tj ET\n';
    objects.push(
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /Font << /F1 3 0 R >> >> /Contents ' + (page + 1) + ' 0 R >>',
      '<< /Length ' + Buffer.byteLength(stream, 'ascii') + ' >>\nstream\n' + stream + 'endstream',
    );
  }
  let pdf = '%PDF-1.4\n';
  const offsets = [0];
  for (let i = 0; i < objects.length; i++) {
    offsets.push(Buffer.byteLength(pdf, 'ascii'));
    pdf += (i + 1) + ' 0 obj\n' + objects[i] + '\nendobj\n';
  }
  const xref = Buffer.byteLength(pdf, 'ascii');
  pdf += 'xref\n0 ' + offsets.length + '\n0000000000 65535 f \n'
    + offsets.slice(1).map(x => String(x).padStart(10, '0') + ' 00000 n \n').join('')
    + 'trailer\n<< /Size ' + offsets.length + ' /Root 1 0 R >>\nstartxref\n' + xref + '\n%%EOF\n';
  return Buffer.from(pdf, 'ascii');
}

export function summarizeReturns(items: ReturnsReportRow[]) {
  let capital = 0n;
  let profitLoss = 0n;
  let payout = 0n;
  for (const row of items) {
    if (!INT_CENTS.test(row.capital_cents) || !INT_CENTS.test(row.profit_loss_cents) || !INT_CENTS.test(row.payout_cents)) {
      throw Error('invalid amount');
    }
    capital += BigInt(row.capital_cents);
    profitLoss += BigInt(row.profit_loss_cents);
    payout += BigInt(row.payout_cents);
  }
  return {
    allocationCount: String(items.length),
    capitalCents: capital.toString(),
    profitLossCents: profitLoss.toString(),
    payoutCents: payout.toString(),
  };
}

export function summarizeTrades(items: TradesReportRow[]) {
  let contributed = 0n;
  let refunded = 0n;
  for (const row of items) {
    if (!INT_CENTS.test(row.contributed_cents) || !INT_CENTS.test(row.refunded_cents)) {
      throw Error('invalid amount');
    }
    contributed += BigInt(row.contributed_cents);
    refunded += BigInt(row.refunded_cents);
  }
  return {
    holdingCount: String(items.length),
    contributedCents: contributed.toString(),
    refundedCents: refunded.toString(),
  };
}

function digestReport(payload: unknown): string {
  return createHash('sha256').update(JSON.stringify(payload)).digest('hex');
}

export function renderReturnsReportCsv(from: string, through: string, items: ReturnsReportRow[]) {
  const summary = summarizeReturns(items);
  const sha256 = digestReport({report: 'returns', currency: 'USD', from, through, summary, items});
  const header: [string, string, boolean][] = [
    ['statement_sha256', sha256, false],
    ['currency', 'USD', false],
    ['from', from, false],
    ['through', through, false],
    ['allocation_count', summary.allocationCount, true],
    ['capital_cents', summary.capitalCents, true],
    ['profit_loss_cents', summary.profitLossCents, true],
    ['payout_cents', summary.payoutCents, true],
  ];
  const lines = header.map(([k, v, n]) => cell(k) + ',' + cell(v, n));
  lines.push([
    'allocation_id', 'listing_id', 'listing_version_id', 'contribution_id',
    'posted_at', 'capital_cents', 'profit_loss_cents', 'payout_cents',
  ].map(x => cell(x)).join(','));
  for (const r of items) {
    lines.push([
      cell(r.allocation_id), cell(r.listing_id), cell(r.listing_version_id), cell(r.contribution_id),
      cell(r.posted_at), cell(r.capital_cents, true), cell(r.profit_loss_cents, true), cell(r.payout_cents, true),
    ].join(','));
  }
  return {sha256, bytes: lines.join('\r\n') + '\r\n'};
}

export function renderReturnsReportPdf(from: string, through: string, items: ReturnsReportRow[]) {
  const summary = summarizeReturns(items);
  const sha256 = digestReport({report: 'returns', currency: 'USD', from, through, summary, items});
  const lines = [
    'Gains and losses / P&L statement | USD | amounts in cents',
    'Period: ' + from + ' through ' + through + ' (UTC)',
    'Statement SHA-256: ' + sha256,
    'Posted settlements: ' + summary.allocationCount,
    'Capital cents: ' + summary.capitalCents,
    'Profit/loss cents: ' + summary.profitLossCents,
    'Payout cents: ' + summary.payoutCents,
    '',
  ];
  for (const r of items) {
    lines.push(
      'Allocation: ' + visible(r.allocation_id),
      'Listing: ' + visible(r.listing_id) + ' (v ' + visible(r.listing_version_id) + ')',
      'Posted: ' + visible(r.posted_at),
      'Capital: ' + r.capital_cents + ' | P/L: ' + r.profit_loss_cents + ' | Payout: ' + r.payout_cents,
      '',
    );
  }
  return {sha256, bytes: buildPdf(lines)};
}

export function renderTradesReportCsv(from: string, through: string, items: TradesReportRow[]) {
  const summary = summarizeTrades(items);
  const sha256 = digestReport({report: 'trades', currency: 'USD', from, through, summary, items});
  const header: [string, string, boolean][] = [
    ['statement_sha256', sha256, false],
    ['currency', 'USD', false],
    ['from', from, false],
    ['through', through, false],
    ['holding_count', summary.holdingCount, true],
    ['contributed_cents', summary.contributedCents, true],
    ['refunded_cents', summary.refundedCents, true],
  ];
  const lines = header.map(([k, v, n]) => cell(k) + ',' + cell(v, n));
  lines.push([
    'listing_id', 'listing_version_id', 'name', 'status', 'stage',
    'contributed_cents', 'refunded_cents', 'contribution_count', 'last_contribution_at',
  ].map(x => cell(x)).join(','));
  for (const r of items) {
    lines.push([
      cell(r.id), cell(r.listing_version_id), cell(r.name), cell(r.status), cell(String(r.stage), true),
      cell(r.contributed_cents, true), cell(r.refunded_cents, true), cell(String(r.contribution_count), true),
      cell(r.last_contribution_at),
    ].join(','));
  }
  return {sha256, bytes: lines.join('\r\n') + '\r\n'};
}

export function renderTradesReportPdf(from: string, through: string, items: TradesReportRow[]) {
  const summary = summarizeTrades(items);
  const sha256 = digestReport({report: 'trades', currency: 'USD', from, through, summary, items});
  const lines = [
    'My trades report | USD | amounts in cents',
    'Period: ' + from + ' through ' + through + ' (UTC)',
    'Statement SHA-256: ' + sha256,
    'Holdings count: ' + summary.holdingCount,
    'Contributed cents: ' + summary.contributedCents,
    'Refunded cents: ' + summary.refundedCents,
    '',
  ];
  for (const r of items) {
    lines.push(
      'Listing: ' + visible(r.name) + ' [' + visible(r.id) + ']',
      'Status: ' + visible(r.status) + ' | Stage: ' + String(r.stage),
      'Last contribution: ' + visible(r.last_contribution_at),
      'Contributed: ' + r.contributed_cents + ' | Refunded: ' + r.refunded_cents,
      '',
    );
  }
  return {sha256, bytes: buildPdf(lines)};
}
