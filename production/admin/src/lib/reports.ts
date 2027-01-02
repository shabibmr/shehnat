import { approvalQueuePage, type QueueCursor, type QueueScope } from '../api/approvalQueue';
import { readCancellation, readExposure, readOperationsOverdue } from '../api/adminReviewModels';
import type { AuditFilters, auditExport } from '../api/auditInbox';
import { bankQueue, type BankStatus } from '../api/bankAccounts';
import { dealBrokers, exposureHistory, type Broker, type BrokerFilters, brokerOverview } from '../api/dealBrokers';
import { api, subjectLabel, type MasterKind } from '../api/endpoints';
import { financialOverview, readTreasuryActivity } from '../api/financialOverview';
import { investorDirectory, investorHub, investorInvestments, investorProfile, investorStatement, investorTransactions, investorWallet, moneyGroups, type InvestorTransactions, type MoneyGroup } from '../api/investors';
import { reversalQueue, topupList, type TopupStatus } from '../api/manualTopups';
import { operationsReporting } from '../api/operationsReporting';
import { overrun } from '../api/overrun';
import { sales } from '../api/sales';
import { readSettlementDiagnostics } from '../api/settlementDiagnostics';
import { staffDirectory, staffRoleList } from '../api/staffIdentity';
import { investmentList, type InvestmentStatus } from '../api/staffInvestments';
import { treasury } from '../api/treasury';
import { validateCancellationEvidence } from './cancellationEvidence';
import { roleLabel } from './roles';
import { collect, collectOffset, facts, money, time, type Cell, type Report, type Section } from './exportReport';
import { brokerHubSections } from './brokerHub';
import { dateTime, humanize } from './format';
import type { AssignmentFilter } from './reviewQueueFilter';

// Every builder reads from the server again with the access this person has now,
// and takes all matching rows, not the page on screen.

const kinds: Record<string, string> = {
  wallet_topup: 'Bank top-up', wallet_topup_reversal: 'Top-up reversed', withdrawal_hold: 'Withdrawal requested', withdrawal_release: 'Withdrawal returned to Wallet',
  listing_investor_funding: 'Investment', listing_manager_funding: 'Deal Broker capital', listing_contribution_refund: 'Investment refunded',
  settlement_v11_distribution: 'Deal payout', settlement_late_recovery: 'Later recovery paid out',
};
export const kindName = (kind: string) => kinds[kind] ?? humanize(kind);

const yes = (v: boolean) => (v ? 'Yes' : 'No');
const counts = (title: string, values: Record<string, string>): Section => ({ title, columns: ['Status', 'Count'], rows: Object.entries(values).map(([k, n]) => [humanize(k), Number(n)]) });
const person = (p: { displayName: string; partyNumber: string }) => `${p.displayName} (${p.partyNumber})`;
/** These server lists stop at 100 rows and do not say whether there are more. */
const capped = (...lists: unknown[][]) => (lists.some((l) => l.length >= 100) ? 'The server lists at most 100 records here, so there may be more.' : undefined);
const notes = (...parts: (string | undefined)[]) => parts.filter(Boolean).join(' ') || undefined;

// Investors

const filterNames: Record<string, string> = { search: 'Search', status: 'Account status', kyc: 'KYC status', expiry: 'ID expiry' };
const expiryName = (v: string) => (v === 'expiring' ? 'Expires within 30 days' : humanize(v));

export async function investorsReport(filters: string): Promise<Report> {
  const items = await collect<Awaited<ReturnType<typeof investorDirectory>>['items'][number], string>((c) => investorDirectory(filters, c));
  return {
    title: 'Investor directory',
    filters: [...new URLSearchParams(filters)].map(([k, v]) => [filterNames[k] ?? k, k === 'search' ? v : expiryName(v)]),
    sections: [{
      title: 'Investors',
      columns: ['Number', 'Name', 'Email', 'Account', 'KYC', 'ID expires', 'Deal Broker', 'Joined'],
      rows: items.map((i) => [i.partyNumber, i.displayName, i.email, humanize(i.status), humanize(i.kycStatus), i.idExpiryDate, yes(i.dealBroker), time(i.createdAt)]),
    }],
  };
}

export async function investorHubReport(): Promise<Report> {
  const h = await investorHub();
  return {
    title: 'Investor summary',
    filters: [['As of', dateTime(h.asOf)]],
    note: 'Counts every customer, Deal Brokers included.',
    sections: [
      facts('Investors', [
        ['All investors', Number(h.total)], ...Object.entries(h.kycStatuses).map(([k, n]): [string, Cell] => [`KYC ${humanize(k).toLowerCase()}`, Number(n)]),
        ['ID expires within 30 days', Number(h.idExpiring)], ['ID expired', Number(h.idExpired)], ['Suspended or closed', Number(h.suspended)],
      ]),
      ...(h.money ? [facts('Investor money', [
        ['Wallet balances', money(h.money.walletBalanceCents)], ['Invested, less refunds', money(h.money.investedCents)],
        ['Outstanding withdrawals', money(h.money.withdrawalCents)], ['Number of outstanding withdrawals', Number(h.money.withdrawalCount)],
      ])] : []),
    ],
  };
}

const assigned = (to: string | null, me: string) => (to === null ? 'Nobody' : to === me ? 'You' : 'Another reviewer');

export async function renewalsReport(me: string): Promise<Report> {
  const list = (expiry: string) => collect<Awaited<ReturnType<typeof investorDirectory>>['items'][number], string>((c) => investorDirectory(`kyc=approved&expiry=${expiry}`, c));
  const waiting = await collect<Awaited<ReturnType<typeof approvalQueuePage>>['items'][number], QueueCursor>((c) => approvalQueuePage('kyc_renewal', 'all', c));
  const expired = await list('expired'), expiring = await list('expiring');
  const section = (title: string, items: typeof expired): Section => ({ title, columns: ['Number', 'Name', 'Email', 'ID expires'], rows: items.map((i) => [i.partyNumber, i.displayName, i.email, i.idExpiryDate]) });
  return {
    title: 'KYC renewals',
    sections: [
      { title: 'Waiting for review', columns: ['Investor', 'Submitted', 'Assigned to'], rows: waiting.map((r) => [r.applicant_name, time(r.requested_at), assigned(r.assigned_to, me)]) },
      section('Expired', expired), section('Expires within 30 days', expiring),
    ],
  };
}

export async function investorProfileReport(id: string): Promise<Report> {
  const { account: a, identity: i, applications, documents, bankAccounts, money: m } = await investorProfile(id);
  const hidden = [!m && 'money', !i && 'identity', !applications && 'application history', !documents && 'documents', !bankAccounts && 'bank accounts'].filter(Boolean);
  return {
    title: 'Investor profile',
    subject: person(a),
    note: hidden.length ? `Your role cannot see: ${hidden.join(', ')}.` : undefined,
    sections: [
      facts('Account', [
        ['Investor number', a.partyNumber], ['Display name', a.displayName], ['Email', a.email], ['Email verified', time(a.emailVerifiedAt)], ['Account status', humanize(a.status)],
        ['Login status', humanize(a.loginStatus)], ['KYC status', humanize(a.kycStatus)], ['KYC approved', time(a.kycVerifiedAt)], ['ID expires', a.idExpiryDate],
        ['Roles', a.roles.map((r) => `${r.role === 'manager' ? 'Deal Broker' : humanize(r.role)} (${humanize(r.status).toLowerCase()})`).join(', ')],
        ['Active restrictions', a.activeRestrictions], ['Language', a.preferredLanguage], ['Joined', time(a.createdAt)],
      ]),
      ...(m ? [facts('Money', [['Wallet balance', money(m.walletBalanceCents)], ['Invested, less refunds', money(m.investedCents)]])] : []),
      ...(i ? [facts('Identity and contact', [
        ['Legal name', [i.firstName, i.middleName, i.lastName].filter(Boolean).join(' ')], ['Date of birth', i.dateOfBirth], ['Nationality', i.nationality], ['Country of residence', i.residence],
        ['Mobile', i.mobile?.value], ['Mobile verified', time(i.mobile?.verifiedAt)],
        ['Address', i.address && [i.address.line1, i.address.line2, i.address.city, i.address.region, i.address.postalCode, i.address.country].filter(Boolean).join(', ')],
        ['Occupation', i.occupation], ['Source of funds', i.sourceOfFunds],
      ])] : []),
      ...(applications ? [{ title: 'KYC and registration history', columns: ['Application', 'Type', 'Status', 'Submitted', 'ID expiry', 'Reason'], rows: applications.map((x): Cell[] => [x.applicationNumber, subjectLabel(x.type), humanize(x.status), time(x.submittedAt), x.idExpiryDate, x.decisionReason]) }] : []),
      ...(documents ? [{ title: 'KYC documents', columns: ['Document', 'Status', 'Virus scan', 'Uploaded', 'Uploaded by'], rows: documents.map((d): Cell[] => [humanize(d.type), humanize(d.status), humanize(d.scanStatus), time(d.createdAt), d.uploadedByStaff ? `${d.uploadedByStaff} (staff)` : 'The investor']) }] : []),
      ...(bankAccounts ? [{ title: 'Bank accounts', columns: ['Bank', 'Country', 'Ending', 'Status', 'Default', 'Added'], rows: bankAccounts.map((b): Cell[] => [b.bankName, b.country, b.lastFour, humanize(b.status), yes(b.isDefault), time(b.createdAt)]) }] : []),
    ],
  };
}

export async function investorInvestmentsReport(id: string): Promise<Report> {
  const [who, d] = await Promise.all([investorWallet(id), investorInvestments(id)]);
  const t = d.totals;
  return {
    title: 'Investor investments',
    subject: person(who),
    filters: [['As of', dateTime(d.asOf)]],
    note: 'Estimated profit comes from the approved terms and is not a promise.',
    sections: [
      facts('Totals', [['Deals', Number(t.dealCount)], ['Invested', money(t.investedCents)], ['Refunded', money(t.refundedCents)], ['Still in deals', money(t.openCents)], ['Paid out', money(t.paidOutCents)], ['Actual profit or loss', money(t.resultCents)]]),
      {
        title: 'Deals',
        columns: ['Listing', 'Deal', 'Deal Broker', 'Status', 'Invested', 'Refunded', 'Still in deal', 'Estimated profit or loss', 'Paid out', 'Actual profit or loss', 'Progress', 'Expected end', 'Settled'],
        rows: d.items.map((h) => [h.listingNumber, h.name, h.brokerName, humanize(h.status), money(h.investedCents), money(h.refundedCents), money(h.openCents), money(h.estimatedProfitCents), money(h.paidOutCents), money(h.resultCents), h.late ? `${h.stageName ?? '—'} (late)` : h.stageName, time(h.expectedEndAt), time(h.settledAt)]),
      },
      { title: 'Shipments', columns: ['Listing', 'Shipment', 'Name', 'Progress'], rows: d.items.flatMap((h) => h.shipments.map((s) => [h.listingNumber, s.number, s.name, s.stageName])) },
    ],
  };
}

export async function investorTransactionsReport(id: string, filters: string): Promise<Report> {
  const who = await investorWallet(id);
  let totals: InvestorTransactions['totals'] | undefined;
  const items = await collect<InvestorTransactions['items'][number], string>(async (c) => {
    const page = await investorTransactions(id, filters, c);
    totals ??= page.totals;
    return page;
  });
  const f = new URLSearchParams(filters), group = f.get('group') as MoneyGroup | null;
  return {
    title: 'Investor transactions',
    subject: person(who),
    filters: [
      ['From (UTC)', f.get('from') ?? 'The beginning'], ['To (UTC)', f.get('to') ?? dateTime(who.asOf)], ['Type', group ? moneyGroups[group] : 'All'],
      ...(f.has('listing') ? [['Deal', items.find((t) => t.deal)?.deal?.number ?? f.get('listing')!] as [string, string]] : []),
    ],
    note: 'Deposits and withdrawals lists the newest 50 requests, whatever the filters.',
    sections: [
      facts('Totals', [['Transactions', Number(totals!.count)], ['In', money(totals!.inCents)], ['Out', money(totals!.outCents)], ['Wallet balance now', money(who.walletBalanceCents)], ['On hold now', money(who.heldCents)]]),
      { title: 'Wallet transactions', columns: ['Posted', 'Type', 'Listing', 'Deal', 'Amount', 'Wallet after', 'Ledger transaction'], rows: items.map((t) => [time(t.postedAt), kindName(t.kind), t.deal?.number, t.deal?.name, money(t.amountCents), money(t.balanceAfterCents), t.transactionId]) },
      { title: 'Deposits and withdrawals', columns: ['Created', 'Type', 'Amount', 'Status', 'Bank reference', 'Reason'], rows: who.requests.map((r) => [time(r.createdAt), humanize(r.type), money(r.amountCents), humanize(r.status), r.reference, r.reason]) },
      { title: 'Records against the ledger', columns: ['Type', 'From the records', 'Posted in the ledger', 'Check'], rows: who.checks.map((c) => [moneyGroups[c.group], money(c.recordedCents), money(c.postedCents), c.matches ? 'Matches' : 'Differs']) },
    ],
  };
}

export async function investorStatementReport(id: string, from: string, to: string): Promise<Report> {
  const d = await investorStatement(id, from, to);
  const sum = (key: 'inCents' | 'outCents') => String(d.groups.reduce((a, g) => a + BigInt(g[key]), 0n));
  const t = d.dealTotals;
  return {
    title: 'Investor statement',
    subject: person(d),
    filters: [['Period (UTC)', `${d.from} to ${d.to}`], ['As of', dateTime(d.asOf)]],
    sections: [
      {
        title: 'Account statement', columns: ['Movement', 'Count', 'In', 'Out', 'Balance'],
        rows: [
          [`Opening balance, ${d.from}`, null, null, null, money(d.openingCents)],
          ...d.groups.map((g): Cell[] => [moneyGroups[g.group], Number(g.count), money(g.inCents), money(g.outCents), null]),
          [`Closing balance, ${d.to}`, null, money(sum('inCents')), money(sum('outCents')), money(d.closingCents)],
        ],
      },
      {
        title: 'Investments and returns', columns: ['Listing', 'Deal', 'Invested', 'Refunded', 'Paid out', 'Profit or loss'],
        rows: d.deals.length ? [...d.deals.map((x): Cell[] => [x.listingNumber, x.name, money(x.investedCents), money(x.refundedCents), money(x.paidOutCents), money(x.resultCents)]), ['Total', null, money(t.investedCents), money(t.refundedCents), money(t.paidOutCents), money(t.resultCents)]] : [],
      },
    ],
  };
}

const entryStatus: Record<InvestmentStatus, string> = { pending: 'Waiting for approval', approved: 'Approved', rejected: 'Rejected' };

export async function staffInvestmentsReport(status: InvestmentStatus): Promise<Report> {
  const items = await collect<Awaited<ReturnType<typeof investmentList>>['items'][number], string>((c) => investmentList(status, c));
  return {
    title: 'Investments added by staff',
    filters: [['Status', entryStatus[status]]],
    sections: [{ title: 'Entries', columns: ['Investor number', 'Investor', 'Listing', 'Deal', 'Amount', 'Recorded', 'Recorded by'], rows: items.map((x) => [x.partyNumber, x.partyName, x.listingNumber, x.dealName, money(x.amountCents), time(x.recordedAt), x.recordedByYou ? 'You' : 'Another staff member']) }],
  };
}

const bankStatus: Record<BankStatus, string> = { pending: 'Waiting for verification', verified: 'Verified', returned: 'Returned for correction', rejected: 'Rejected' };

export async function bankAccountsReport(status: BankStatus): Promise<Report> {
  const items = await collect<Awaited<ReturnType<typeof bankQueue>>['items'][number], string>((c) => bankQueue(status, c));
  return {
    title: 'Bank accounts',
    filters: [['Status', bankStatus[status]]],
    note: 'Full account numbers are never exported.',
    sections: [{ title: 'Accounts', columns: ['Number', 'Party', 'Bank', 'Country', 'Ending', 'Status', 'Submitted'], rows: items.map((x) => [x.partyNumber, x.partyName, x.bankName, x.bankCountry, x.lastFour, bankStatus[x.status], time(x.submittedAt)]) }],
  };
}

export async function rejectedRegistrationsReport(): Promise<Report> {
  const { items } = await api.rejectedRegistrations();
  return { title: 'Rejected registrations', note: capped(items), sections: [{ title: 'Registrations', columns: ['Applicant', 'Type', 'Revision', 'Reason', 'Application'], rows: items.map((x) => [x.display_name, subjectLabel(x.application_type), x.current_revision, x.decision_reason, x.id]) }] };
}

export async function reviewQueueReport(type: string, assignment: AssignmentFilter, me: string, scope?: QueueScope): Promise<Report> {
  const items = await collect<Awaited<ReturnType<typeof approvalQueuePage>>['items'][number], QueueCursor>((c) => approvalQueuePage(type, assignment, c, scope));
  const assignments: Record<AssignmentFilter, string> = { all: 'All assignments', mine: 'Assigned to me', unassigned: 'Unassigned', other: 'Other reviewer' };
  return {
    title: scope === 'broker' ? 'Pending broker approvals' : 'Review queue',
    filters: [['Request type', type ? subjectLabel(type) : 'All types'], ['Assignment', assignments[assignment]]],
    note: 'Only requests you may review.',
    sections: [{ title: 'Requests', columns: ['Type', 'Applicant', 'Requested', 'Step', 'Status', 'Assigned to', 'Request'], rows: items.map((r) => [subjectLabel(r.subject_type), r.applicant_name, time(r.requested_at), r.step_name, humanize(r.status), assigned(r.assigned_to, me), r.id]) }],
  };
}

// Brokers and opportunities

export async function dealBrokersReport(filters: BrokerFilters, country: string): Promise<Report> {
  const items = await collect<Broker, string>((c) => dealBrokers(c, filters));
  const used: [string, string][] = [['Search', filters.q], ['Role status', filters.status && humanize(filters.status)], ['KYC', filters.kycStatus && humanize(filters.kycStatus)], ['Registration country', filters.countryId && country]];
  return { title: 'Deal Brokers', filters: used.filter(([, v]) => v), sections: [{ title: 'Deal Brokers', columns: ['Deal Broker', 'Role status', 'Exposure limit', 'Record'], rows: items.map((b) => [b.name ?? b.displayName, humanize(b.status), money(b.limit), b.id]) }] };
}

export async function brokerHubReport(): Promise<Report> {
  const h = await brokerOverview();
  return {
    title: 'Broker Hub',
    filters: [['As of', dateTime(h.asOf)]],
    sections: brokerHubSections(h).map((s) => facts(s.title, s.rows.map((r): [string, Cell] =>
      [r.label, 'count' in r ? r.count ?? 'Unavailable' : r.cents === null ? 'Unavailable' : money(r.cents)]))),
  };
}

export async function exposureHistoryReport(id: string, name: string): Promise<Report> {
  const items = await collect<Awaited<ReturnType<typeof exposureHistory>>['items'][number], string>((c) => exposureHistory(id, c));
  return {
    title: 'Exposure history', subject: name,
    note: 'Older approvals may not record a source or reason.',
    sections: [{ title: 'Exposure history', columns: ['Recorded', 'Event', 'Source', 'Previous limit', 'New limit', 'Profile version', 'Reason', 'Actor'], rows: items.map((r) => [time(r.createdAt), humanize(r.kind), r.source && humanize(r.source), money(r.previous), money(r.next), r.profileVersion, r.reason, r.actorId]) }],
  };
}

export async function listingsReport(): Promise<Report> {
  const { items } = await api.staffListings();
  return {
    title: 'Listings in review', note: capped(items),
    sections: [{ title: 'Listings', columns: ['Listing', 'Name', 'Status', 'Funding target', 'Expected sale', 'Cycle (days)', 'Shareholder listing', 'Waiver requested'], rows: items.map((l) => [l.listing_number, l.name, humanize(l.status), money(l.funding_target_cents), money(l.expected_sale_cents), l.cycle_days, yes(l.shareholder.shareholderListing), yes(l.shareholder.waiverRequested)]) }],
  };
}

const percent = (v: string) => (Number.isFinite(Number(v)) ? `${Number(v)}%` : null);
const partyRole = (code: string) => (code === 'manager' ? 'Deal Broker' : humanize(code));

export async function listingReport(id: string): Promise<Report> {
  const [d, countries, categories] = await Promise.all([api.staffListing(id), api.countries(), api.categories()]);
  const { listing, plan: p, shipments = [], parties = [], totals } = d;
  const country = (x: string | null) => countries.items.find((c) => c.id === x)?.name ?? null;
  return {
    title: 'Listing plan',
    subject: `${listing.listing_number}${p ? ` · ${p.name}` : ''}`,
    note: p ? undefined : 'This listing has no submitted plan yet.',
    sections: [
      facts('Terms', [
        ['Status', humanize(listing.status)], ['Created', time(listing.created_at)],
        ...(p ? [
          ['Revision', p.revision], ['Category', categories.items.find((c) => c.id === p.category_id)?.name], ['Origin', country(p.origin_country_id)], ['Destination', country(p.destination_country_id)],
          ['Funding target', money(p.funding_target_cents)], ['Expected sale', money(p.expected_sale_cents)], ['Deal Broker deposit, of the funding target', percent(p.manager_capital_pct)],
          ['Investor share of net profit', percent(p.investor_profit_pct)], ['Minimum investment', money(p.minimum_investment_cents)], ['Cycle (days)', p.cycle_days], ['Product certificate', p.product_certificate],
        ] as [string, Cell][] : []),
        ...(totals ? [['Plan total (goods and Step costs)', money(totals.calculated_target_cents)], ['Plan expected sale', money(totals.calculated_sale_cents)], ['Plan cycle (days)', Number(totals.calculated_cycle_days)]] as [string, Cell][] : []),
      ]),
      { title: 'Parties', columns: ['Role', 'Name', 'Country'], rows: parties.map((x) => [partyRole(x.role_code), x.counterparty_name, country(x.country_id)]) },
      { title: 'Shipments', columns: ['Shipment', 'Name', 'Planned start (days after funding)', 'Expected cost of goods', 'Expected sale', 'Container'], rows: shipments.map((s) => [s.shipment_number, s.name, s.planned_start_days, money(s.expected_goods_cost_cents), money(s.expected_sale_cents), s.container_description]) },
      { title: 'Goods', columns: ['Shipment', 'Goods', 'Product list', 'Quantity', 'Unit'], rows: shipments.flatMap((s) => s.items.map((g) => [s.shipment_number, g.description, g.product_name, g.quantity, g.unit])) },
      { title: 'Steps', columns: ['Shipment', 'Step number', 'Step', 'Owner', 'Duration (days)', 'Planned cost', 'Stage', 'Needs verification', 'Required documents'], rows: shipments.flatMap((s) => s.steps.map((t) => [s.shipment_number, t.sequence_no, t.name, partyRole(t.owner_kind), t.planned_duration_days, money(t.planned_cost_cents), t.stage_no, yes(t.verification_required), t.requirements.map((r) => humanize(r.document_type) + (r.required ? '' : ' (optional)')).join(', ')])) },
    ],
  };
}

// Shipments and payouts

const requireReconciliation = 'Recorded amounts. Not a certified reconciliation or a settlement approval.';

export async function salesReport(listing: string, shipment: string, name: string, finance: boolean): Promise<Report> {
  const [{ sale, collection }, recon, first] = await Promise.all([sales.shipment(shipment), sales.reconciliation(listing), sales.proceeds(listing, 0)]);
  const receipts = sale ? await collectOffset((o) => sales.receipts(sale.id, o)) : [];
  const shortfalls = sale ? await collectOffset((o) => sales.shortfalls(sale.id, o)) : [];
  const exceptions = sale && finance ? await collectOffset((o) => sales.exceptions(sale.id, o)) : [];
  const page = (o: number) => (o === 0 ? Promise.resolve(first) : sales.proceeds(listing, o));
  const sources = await collectOffset(async (o) => { const p = await page(o); return { items: p.receipts, hasMore: p.receiptsHasMore }; });
  const allocations = await collectOffset(page);
  return {
    title: 'Sales and proceeds', subject: name,
    note: notes(requireReconciliation, sale ? undefined : 'No sale is recorded for this shipment.', finance ? undefined : 'Payment exceptions are shown to Finance only.'),
    sections: [
      facts('Shipment sale', sale ? [
        ['Status', humanize(sale.status)], ['Invoice', sale.invoiceReference], ['Invoice date', sale.invoiceDate], ['Expected sale', money(sale.expectedSaleCents)], ['Invoice amount', money(sale.invoiceAmountCents)], ['Received', money(sale.receivedCents)],
        ['Approved shortfall', money(sale.approvedShortfallCents)], ['Outstanding', money(sale.outstandingCents)], ['Collection', humanize(sale.collectionStatus)],
      ] : [['Collection', humanize(collection.collectionStatus)]]),
      { title: 'Receipt requests', columns: ['Received', 'Amount', 'Status', 'Bank reference', 'Payer', 'Posted receipt', 'Reason', 'Request'], rows: receipts.map((r) => [time(r.received_at), money(r.amount_cents), humanize(r.status), r.external_reference, r.payer_name, r.posted_receipt_id, r.decision_reason, r.id]) },
      { title: 'Shortfall requests', columns: ['Created', 'Amount', 'Receipts at the time', 'Status', 'Reason'], rows: shortfalls.map((r) => [time(r.created_at), money(r.amount_cents), money(r.receipt_snapshot_cents), humanize(r.status), r.reason]) },
      ...(finance ? [{ title: 'Payment exceptions', columns: ['Detected', 'Observed', 'Remaining', 'Excess', 'Status', 'Bank reference', 'Independently verified'], rows: exceptions.map((e): Cell[] => [time(e.detected_at), money(e.observed_amount_cents), money(e.remaining_cents), money(e.excess_cents), humanize(e.reconciliation_status), e.external_reference, yes(e.independently_verified)]) }] : []),
      facts('Listing reconciliation', [
        ['Capital', money(recon.capitalCents)], ['Refunds', money(recon.refundCents)], ['Receipts', money(recon.receivedCents)], ['Paid expenses', money(recon.paidExpenseCents)], ['Expected escrow', money(recon.expectedEscrowCents)],
        ['Actual escrow', money(recon.actualEscrowCents)], ['Status', humanize(recon.reconciliationStatus)], ['Blockers', recon.blockers.join('; ')],
      ]),
      facts('Sale proceeds', [['Received', money(first.receivedCents)], ['Reserved', money(first.reservedCents)], ['Consumed', money(first.consumedCents)], ['Available', money(first.availableCents)], ['Capital committed', money(first.capitalCommittedCents)], ['Status', humanize(first.reconciliationStatus)]]),
      { title: 'Confirmed source receipts', columns: ['Receipt', 'Shipment', 'Received', 'Reserved', 'Consumed', 'Available'], rows: sources.map((r) => [r.id, r.shipment_id, money(r.amount_cents), money(r.reserved_cents), money(r.consumed_cents), money(r.available_cents)]) },
      { title: 'Allocations between shipments', columns: ['Created', 'Amount', 'Status', 'Source receipt', 'Target expense', 'Expense payment', 'Reason'], rows: allocations.map((r) => [time(r.created_at), money(r.amount_cents), humanize(r.status), r.receipt_id, r.target_expense_id, r.expense_payment_id, r.reason]) },
    ],
  };
}

export async function overrunReport(listing: string, shipment: string, name: string): Promise<Report> {
  const [s, expenses] = await Promise.all([overrun.summary(listing, 0), overrun.expenses(shipment)]);
  const items = await collectOffset((o) => (o === 0 ? Promise.resolve(s) : overrun.summary(listing, o)));
  return {
    title: 'Overrun funding', subject: name,
    note: notes(requireReconciliation, expenses.hasMore ? 'The server returns only the first 100 shipment expenses, so some are missing here.' : undefined),
    sections: [
      facts('Listing capital', [
        ['Original target', money(s.originalTargetCents)], ['Initial capital', money(s.initialCapitalCents)], ['Overrun capital', money(s.overrunCapitalCents)], ['Total net capital', money(s.totalNetCapitalCents)],
        ['Expected escrow', money(s.expectedEscrowCents)], ['Actual escrow', money(s.actualEscrowCents)], ['Status', humanize(s.reconciliationStatus)],
      ]),
      { title: 'Overrun requests', columns: ['Created', 'Status', 'Expense', 'Budget excess', 'Reserved proceeds', 'Treasury shortfall', 'Reason', 'Decision reason', 'Request'], rows: items.map((r) => [time(r.created_at), humanize(r.status), money(r.amount_cents), money(r.budget_excess_cents), money(r.proceeds_cents), money(r.shortfall_cents), r.reason, r.decision_reason, r.id]) },
      { title: 'Shipment expenses', columns: ['Created', 'Expense', 'Kind', 'Status', 'Planned', 'Actual', 'Paid'], rows: expenses.items.map((e) => [time(e.created_at), e.description, humanize(e.expense_kind), humanize(e.status), money(e.planned_amount_cents), money(e.actual_amount_cents), money(e.paid_cents)]) },
    ],
  };
}

// Treasury and accounting

const unaudited = 'Read-only ledger figures, not a certified reconciliation. Each part has its own as-of time.';

export async function treasuryReport(): Promise<Report> {
  const [t, f, e] = await Promise.all([financialOverview.treasury(), financialOverview.financial(), readExposure()]);
  return {
    title: 'Treasury and Reserve overview', note: unaudited,
    sections: [
      facts('Treasury', [['As of', time(t.asOf)], ['Treasury ledger balance', money(t.treasuryBalanceCents)], ['Proposed requests', money(t.proposedRequestCents)], ['Approved requests', money(t.approvedRequestCents)], ['Gross executed Treasury contributions', money(t.grossExecutedContributionCents)]]),
      counts('Funding requests by status', t.fundingStatuses),
      facts('Ledger balances by account type', [['As of', time(f.asOf)], ...Object.entries(f.accountBalancesCents).map(([k, v]): [string, Cell] => [humanize(k), money(v)])]),
      counts('Withdrawals by status', f.withdrawalStatuses),
      facts('Treasury principal exposure', [
        ['As of', time(e.asOf)], ['Gross contributed', money(e.grossContributionCents)], ['Refunded', money(e.refundCents)], ['Posted settlement principal', money(e.postedSettlementPrincipalCents)],
        ['Recorded outstanding principal', money(e.outstandingPrincipalCents)], ['Treasury balance', money(e.treasuryBalanceCents)], ['Reserve balance', money(e.reserveBalanceCents)], ['Unmatched evidence', Number(e.unmatchedCount)],
      ]),
    ],
  };
}

export async function treasuryActivityReport(from: string, until: string): Promise<Report> {
  const items = await collect<Awaited<ReturnType<typeof readTreasuryActivity>>['items'][number], string>((c) => readTreasuryActivity(from, until, c));
  return {
    title: 'Treasury funding history',
    filters: [['Created from (UTC)', from], ['Created before (UTC)', until]],
    note: 'Status is the status now, not at the end date.',
    sections: [{ title: 'Requests', columns: ['Created', 'Type', 'Status', 'Amount', 'Listing', 'Request'], rows: items.map((i) => [time(i.createdAt), humanize(i.requestType), humanize(i.status), money(i.amountCents), i.listingId, i.id]) }],
  };
}

export async function treasuryQueuesReport(): Promise<Report> {
  const [overdue, requests] = await Promise.all([treasury.overdue(), treasury.requests()]);
  const withdrawals = await collectOffset((o) => treasury.withdrawals(o));
  return {
    title: 'Treasury queues', note: capped(overdue.items, requests.items)?.replace('here', 'for overdue funding and funding requests'),
    sections: [
      { title: 'Overdue funding', columns: ['Listing', 'Remaining', 'Live since', 'Record'], rows: overdue.items.map((x) => [x.name, money(x.remaining_cents), time(x.live_at), x.id]) },
      { title: 'Funding requests', columns: ['Created', 'Type', 'Amount', 'Status', 'Reason', 'Listing', 'Request'], rows: requests.items.map((x) => [time(x.created_at), humanize(x.request_type), money(x.amount_cents), humanize(x.status), x.reason, x.listing_id, x.id]) },
      { title: 'Withdrawals', columns: ['Created', 'Amount', 'Status', 'Hold', 'Bank', 'Ending', 'Finance approved', 'Owner approved', 'Withdrawal'], rows: withdrawals.map((x) => [time(x.created_at), money(x.amount_cents), humanize(x.status), humanize(x.hold_status), x.bank_name_snapshot, x.bank_last_four_snapshot, yes(!!x.finance_approved_by), yes(!!x.owner_approved_by), x.id]) },
    ],
  };
}

export async function cancellationReport(listing: string): Promise<Report> {
  const read = async (offset: number) => validateCancellationEvidence(await readCancellation(listing, offset), offset);
  const first = await read(0), r = first.request;
  const items = await collectOffset((o) => (o === 0 ? Promise.resolve(first) : read(o)));
  return {
    title: 'Cancellation and refunds', subject: `Listing ${listing}`,
    filters: [['As of', dateTime(first.asOf)]],
    sections: [
      facts('Summary', [
        ['Listing status', humanize(first.listingStatus)], ['Gross contributions', money(first.grossCents)], ['Refunded', money(first.refundedCents)], ['Escrow', money(first.escrowCents)], ['Contributions', Number(first.contributionCount)], ['Unmatched', Number(first.unmatchedCount)],
        ...(r ? [['Request', r.id], ['Request status', humanize(r.status)], ['Requested', time(r.createdAt)], ['Reason', r.reason], ['Decision reason', r.decisionReason], ['Executed', time(r.executedAt)]] as [string, Cell][] : [['Request', 'None']] as [string, Cell][]),
      ]),
      { title: 'Original-source evidence', columns: ['Source', 'Contributed', 'Journal matches', 'Refunded', 'Refund matches', 'Contribution', 'Journal', 'Refund journal'], rows: items.map((e) => [humanize(e.source), money(e.amountCents), yes(e.originalMatched), money(e.refundCents), e.refundMatched === null ? null : yes(e.refundMatched), e.contributionId, e.originalJournalId, e.refundJournalId]) },
    ],
  };
}

export async function settlementDiagnosticsReport(listing: string): Promise<Report> {
  const items = await collect<Awaited<ReturnType<typeof readSettlementDiagnostics>>['items'][number], number>(async (c) => { const p = await readSettlementDiagnostics(listing, c); return { items: p.items, nextCursor: p.nextBefore }; });
  return {
    title: 'Settlement diagnostics', subject: `Listing ${listing}`,
    note: 'Recorded diagnostics only. Not a settlement approval.',
    sections: [{ title: 'Diagnostics', columns: ['Revision', 'Captured', 'Listing status', 'Disposition', 'Capital', 'Refunds', 'Receipts', 'Expenses', 'Escrow', 'Evidence hash'], rows: items.map((x) => [x.revision, time(x.capturedAt), humanize(x.listingStatus), x.reviewDisposition ? humanize(x.reviewDisposition) : 'Not examined', money(x.capitalCents), money(x.refundCents), money(x.receiptCents), money(x.expenseCents), money(x.escrowCents), x.evidenceHash]) }],
  };
}

export async function topupsReport(status: TopupStatus, me: string): Promise<Report> {
  const [items, reversals] = await Promise.all([collect<Awaited<ReturnType<typeof topupList>>['items'][number], string>((c) => topupList(status, c)), reversalQueue()]);
  return {
    title: 'Bank top-ups', filters: [['Status', entryStatus[status]]],
    note: capped(reversals.items)?.replace('here', 'for reversals'),
    sections: [
      { title: 'Entries', columns: ['Number', 'Party', 'Amount', 'Bank reference', 'Receiving account', 'Received', 'Recorded', 'Recorded by', 'Reversed'], rows: items.map((x) => [x.partyNumber, x.partyName, money(x.amountCents), x.bankReference, x.receivingAccountRef, x.receivedOn, time(x.recordedAt), x.recordedBy === me ? 'You' : 'Another staff member', yes(x.reversed)]) },
      { title: 'Reversals waiting for approval', columns: ['Number', 'Party', 'Amount', 'Bank reference', 'Wallet is short'], rows: reversals.items.map((x) => [x.partyNumber, x.partyName, money(x.amountCents), x.bankReference, yes(x.insufficientFunds)]) },
    ],
  };
}

export async function shareholdersReport(): Promise<Report> {
  const items = await collectOffset(api.shareholders);
  return { title: 'Shareholders', sections: [{ title: 'Accounts', columns: ['Name', 'Designation', 'Eligible', 'Record'], rows: items.map((x) => [x.display_name, humanize(x.shareholder_status), yes(x.eligible), x.id]) }] };
}

export async function ledgerBalancesReport(): Promise<Report> {
  const f = await financialOverview.financial();
  return {
    title: 'Ledger balances', filters: [['As of', dateTime(f.asOf)], ['Reconciliation', humanize(f.reconciliationStatus)]],
    note: 'External clearing is excluded, so this is not a trial balance.',
    sections: [{ title: 'Balances by account type', columns: ['Account type', 'Balance'], rows: Object.entries(f.accountBalancesCents).map(([k, v]) => [humanize(k), money(v)]) }],
  };
}

// Dashboard and operations

export async function platformReport(): Promise<Report> {
  const o = await api.managementOverview();
  return { title: 'Platform overview', filters: [['As of', dateTime(o.asOf)]], sections: [counts('Listings', o.listingStatuses), counts('Applications', o.applicationStatuses), counts('Live shipment steps', o.liveShipmentSteps)] };
}

export async function overdueShipmentsReport(): Promise<Report> {
  const items = await collectOffset(readOperationsOverdue);
  return {
    title: 'Overdue shipments', note: 'Uses the server schedule, including approved amendments.',
    sections: [{ title: 'Shipments', columns: ['Listing', 'Shipment', 'Listing late', 'Listing expected', 'Late Steps', 'Earliest late Step', 'Shipment record'], rows: items.map((x) => [x.listingName, x.shipmentName, yes(x.listingLate), time(x.listingExpectedAt), Number(x.lateStepCount), time(x.earliestLateStepAt), x.shipmentId]) }],
  };
}

export async function operationsReport(range: { from: string; until: string } | null): Promise<Report> {
  const [o, a] = await Promise.all([operationsReporting.overview(), range && operationsReporting.activity(range.from, range.until)]);
  return {
    title: 'Operations overview',
    filters: [['As of', dateTime(o.asOf)], ...(range ? [['Activity created (UTC)', `${range.from} up to, not including, ${range.until}`] as [string, string]] : [])],
    note: notes(o.amendmentAware ? undefined : 'The overview does not cover amendments.', a ? 'Expense and Step statuses are the statuses now.' : undefined),
    sections: [
      facts('Live', [['Live listings', Number(o.liveListings)]]), counts('Live shipment stages', o.shipmentStages), counts('Live listing expenses', o.expenseStatuses),
      ...(a ? [counts('Execution actions', a.executionActions), counts('Current expense statuses', a.expenseCurrentStatuses), counts('Amendment actions', a.amendmentActions), counts('Incident actions', a.incidentActions), counts('Current Step statuses', a.effectiveStepCurrentStatuses)] : []),
    ],
  };
}

// Masters, settings, staff and audit

export async function countriesReport(search: string): Promise<Report> {
  const { items } = await api.countries();
  const match = search.trim().toLowerCase();
  return { title: 'Countries', filters: match ? [['Search', search.trim()]] : [], sections: [{ title: 'Countries', columns: ['Country', 'ISO 2', 'ISO 3', 'Phone code'], rows: items.filter((c) => c.name.toLowerCase().includes(match)).map((c) => [c.name, c.iso2, c.iso3, c.phone_code]) }] };
}

export async function masterDataReport(kind: MasterKind): Promise<Report> {
  const items = await collectOffset((o) => api.masterData(kind, o));
  const title = humanize(kind);
  if (kind === 'country-restrictions') {
    const countries = await api.countries();
    return { title, sections: [{ title, columns: ['Country', 'Restriction', 'Reason', 'From', 'Status', 'Revoked'], rows: items.map((r) => [countries.items.find((c) => c.id === r.country_id)?.name ?? r.country_id, humanize(r.restriction_type), r.reason, time(r.effective_from), r.revoked_at ? 'Revoked' : 'Not revoked', time(r.revoked_at)]) }] };
  }
  if (kind === 'prohibited-goods') return { title, sections: [{ title, columns: ['Goods', 'Status'], rows: items.map((r) => [r.name, r.is_active ? 'Active' : 'Inactive']) }] };
  return { title, sections: [{ title, columns: ['Code', 'Name', 'Parent', 'Sort order', 'Status'], rows: items.map((r) => [r.code, r.name, r.parent_id && (items.find((x) => x.id === r.parent_id)?.name ?? r.parent_id), r.sort_order, r.is_active ? 'Active' : 'Inactive']) }] };
}

export async function productsReport(q: string, categoryId: string): Promise<Report> {
  const [items, categories, countries] = await Promise.all([collectOffset((o) => api.products(q, categoryId, o)), collectOffset((o) => api.masterData('product-categories', o)), api.countries()]);
  const category = (id: string) => categories.find((c) => c.id === id)?.name ?? id;
  return {
    title: 'Products', filters: [['Search', q || 'None'], ['Category', categoryId ? category(categoryId) : 'All categories']],
    sections: [{
      title: 'Products', columns: ['Code', 'Name', 'Grade', 'Category', 'Unit', 'HS code', 'Origin', 'Packaging', 'Net weight (kg)', 'Shelf life (days)', 'Storage', 'Certificates', 'Status'],
      rows: items.map((p) => [p.code, p.name, p.grade, category(p.category_id), p.unit, p.hs_code, countries.items.find((c) => c.id === p.origin_country_id)?.name, p.packaging, p.net_weight_kg, p.shelf_life_days, p.storage_conditions, p.certificates.join(', '), p.is_active ? 'Active' : 'Inactive']),
    }],
  };
}

export async function settingsReport(): Promise<Report> {
  const { items } = await api.settings();
  const text = (v: unknown) => (v === null || v === undefined ? null : typeof v === 'object' ? JSON.stringify(v) : String(v));
  return { title: 'Settings', sections: [{ title: 'Settings', columns: ['Category', 'Setting', 'Value', 'Type', 'Editable', 'Version'], rows: items.map((s) => [humanize(s.category), s.key, text(s.value), s.value_type, yes(s.is_editable), s.version]) }] };
}

export async function staffReport(): Promise<Report> {
  const items = await collect<Awaited<ReturnType<typeof staffDirectory>>['items'][number], string>(staffDirectory);
  // Custom roles have generated codes; the file shows the names the owner gave them.
  const roles = await staffRoleList();
  const label = (code: string) => { const role = roles.find((r) => r.code === code); return role ? roleLabel(role) : humanize(code); };
  return { title: 'Staff directory', sections: [{ title: 'Staff accounts', columns: ['Name', 'Signs in with', 'Status', 'Roles'], rows: items.map((s) => [s.displayName, s.username ?? `Google · ${s.email}`, humanize(s.status), s.roles.map(label).join(', ')]) }] };
}

export function auditReport(filters: AuditFilters, data: Awaited<ReturnType<typeof auditExport>>): Report {
  return {
    title: 'Audit log',
    filters: [['From (UTC)', filters.from.slice(0, 10)], ['Before (UTC)', filters.to.slice(0, 10)], ['Action', filters.action || 'All'], ['Entity type', filters.entityType || 'All'], ['Entity', filters.entityId || 'All']],
    note: 'Metadata only. Sensitive details are left out.',
    sections: [{ title: 'Audit events', columns: ['Recorded', 'Action', 'Entity type', 'Entity', 'Actor'], rows: data.items.map((r) => [time(r.created_at), r.action, humanize(r.entity_type), r.entity_id, r.actor_kind === 'system' ? 'System' : r.actor_id]) }],
  };
}
