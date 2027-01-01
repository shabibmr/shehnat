import { describe, expect, it, vi } from 'vitest';
import { renderToStaticMarkup } from 'react-dom/server';
import { MemoryRouter } from 'react-router';
import { transactionQuery, type InvestorInvestments, type InvestorWallet } from '../api/investors';
import type { InvestmentDetail } from '../api/staffInvestments';
import { amountProblem, InvestmentFacts } from './AddInvestmentPage';
import { InvestmentsView } from './InvestorInvestmentsPage';
import { statementPeriod } from './InvestorReportsPage';
import { WalletChecks } from './InvestorTransactionsPage';

vi.mock('../auth/auth', () => ({ useMe: () => ({ id: 'staff', permissions: ['treasury.manage'] }) }));
const render = (node: React.ReactNode) => renderToStaticMarkup(<MemoryRouter>{node}</MemoryRouter>);
const id = '00000000-0000-4000-8000-000000000001';

describe('investor money', () => {
  const open: InvestorInvestments['items'][number] = {
    listingId: id, listingNumber: 'L-1', name: 'Rice', status: 'live', brokerName: 'Broker', contributionCount: 2, investedCents: '75000', refundedCents: '0', openCents: '75000',
    estimatedProfitCents: '12914', paidOutCents: null, resultCents: null, settledAt: null, stage: 1, stageName: 'Goods purchased', expectedEndAt: null, late: false, shipments: [],
  };
  const totals = { dealCount: '1', investedCents: '75000', refundedCents: '0', openCents: '75000', paidOutCents: '0', resultCents: '0' };
  it('shows an estimate for an open deal and the actual result for a settled one', () => {
    const html = render(<InvestmentsView id={id} data={{ asOf: '', totals, items: [open] }} />);
    expect(html).toContain('USD 129.14 (from the approved terms)');
    expect(html).toContain('Not settled yet');
    const done = render(<InvestmentsView id={id} data={{ asOf: '', totals, items: [{ ...open, openCents: '0', estimatedProfitCents: null, paidOutCents: '70000', resultCents: '-5000', settledAt: '2027-01-01T00:00:00Z' }] }} />);
    expect(done).toContain('-USD 50.00');
    expect(done).not.toContain('Estimated profit');
  });
  it('names the record type that differs from the ledger', () => {
    const wallet = { checks: [{ group: 'deposit', recordedCents: '100', postedCents: '200', matches: false }, { group: 'payout', recordedCents: '0', postedCents: '0', matches: true }] } as InvestorWallet;
    expect(render(<WalletChecks wallet={wallet} />)).toContain('Deposits: records and ledger differ');
    expect(render(<WalletChecks wallet={{ ...wallet, checks: wallet.checks.slice(1) }} />)).toContain('Every record matches');
  });
  it('drops filters the server would refuse', () => {
    expect(transactionQuery(new URLSearchParams({ from: '2026-01-01', to: 'x', group: 'toString', listing: 'y' })).toString()).toBe('from=2026-01-01');
    expect(transactionQuery(new URLSearchParams({ group: 'payout', listing: id })).toString()).toBe(`group=payout&listing=${id}`);
  });
  it('reports the current UTC month unless dates are given', () => {
    const now = new Date('2027-01-02T01:00:00Z');
    expect(statementPeriod(new URLSearchParams(), now)).toEqual({ from: '2027-01-01', to: '2027-01-02' });
    expect(statementPeriod(new URLSearchParams({ from: '2026-05-01' }), now).from).toBe('2026-05-01');
  });
});

describe('add investment', () => {
  const deal = { remainingCents: '5000', minimumCents: '1000' };
  it('explains each amount limit and allows the exact remainder', () => {
    expect(amountProblem(null, deal, '9999')).toContain('Enter an amount');
    expect(amountProblem('5001', deal, '9999')).toContain('is left');
    expect(amountProblem('999', deal, '9999')).toContain('minimum');
    expect(amountProblem('5000', deal, '4999')).toContain('does not hold');
    expect(amountProblem('1000', deal, '1000')).toBeNull();
    expect(amountProblem('500', { ...deal, remainingCents: '500' }, '9999')).toBeNull();
  });
  const entry: InvestmentDetail = {
    id, partyId: id, partyNumber: 'P-1', partyName: 'Shown', partyLegalName: 'Legal', listingId: id, listingNumber: 'L-1', dealName: 'Rice', amountCents: '2500000', status: 'pending', version: 1,
    recordedAt: '2027-01-01T00:00:00Z', recordedByYou: false, recordedByName: 'A', decidedByName: null, consentSignedOn: '2027-01-01', consentMimeType: 'application/pdf', walletBalanceCents: '1', decidedAt: null,
    decisionReason: null, transactionId: null, ownerApprovalRequired: true, enabled: true, canDecide: true, canApprove: false, blockedReason: null,
  };
  it('says why the current person cannot approve', () => {
    expect(render(<InvestmentFacts entry={entry} />)).toContain('Only the owner can approve');
    expect(render(<InvestmentFacts entry={{ ...entry, recordedByYou: true, canDecide: false }} />)).toContain('A different staff member');
    expect(render(<InvestmentFacts entry={{ ...entry, blockedReason: 'wallet_too_low' }} />)).toContain('The Wallet does not hold this amount');
  });
});
