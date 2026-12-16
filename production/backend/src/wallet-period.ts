import {createHash} from 'node:crypto';
import type {FastifyRequest} from 'fastify';
import type {Pool} from 'pg';
import {ApiError, identity, type Verify} from './auth.js';
import {tx} from './db.js';

const statementPageSize = 100;
const maxStatementRows = 1000;

// Compute the statement and the filtered page in the same PostgreSQL snapshot.
// Ledger balances are the sum of signed entries on posted journals (migration 004).
// An actor may have several entries in one journal, so net them before counting
// credits and debits. Holds have separate accounts and never enter wallet totals.
const walletPeriodQuery = (forStatement: boolean) => `
WITH bounds AS (
  SELECT $6::date::timestamp AT TIME ZONE 'UTC' AS start_at,
         ($7::date+1)::timestamp AT TIME ZONE 'UTC' AS end_at
), accounts AS MATERIALIZED (
  SELECT id,kind FROM ledger_accounts
  WHERE party_id=$1 AND kind IN ('wallet','withdrawal_hold','compliance_hold')
), journals AS MATERIALIZED (
  SELECT t.id,t.kind,t.posted_at,a.kind AS account_kind,
         sum(e.amount_cents) AS amount,t.posted_at>=b.start_at AS in_period
  FROM accounts a JOIN ledger_entries e ON e.account_id=a.id
  JOIN ledger_transactions t ON t.id=e.transaction_id CROSS JOIN bounds b
  WHERE t.status='posted' AND t.posted_at<b.end_at
  GROUP BY t.id,t.kind,t.posted_at,a.kind,b.start_at
), totals AS (
  SELECT
    coalesce(sum(amount) FILTER (WHERE account_kind='wallet' AND NOT in_period),0)::text AS opening,
    coalesce(sum(amount) FILTER (WHERE account_kind='wallet' AND in_period AND amount>0),0)::text AS credits,
    coalesce(-sum(amount) FILTER (WHERE account_kind='wallet' AND in_period AND amount<0),0)::text AS debits,
    coalesce(sum(amount) FILTER (WHERE account_kind='wallet'),0)::text AS closing,
    coalesce(sum(amount) FILTER (WHERE account_kind='withdrawal_hold'),0)::text AS withdrawal,
    coalesce(sum(amount) FILTER (WHERE account_kind='compliance_hold'),0)::text AS compliance,
    count(*) FILTER (WHERE account_kind='wallet' AND in_period)::text AS journal_count
    ${forStatement ? '' : `,encode(sha256(convert_to(coalesce(string_agg(id::text,',' ORDER BY id)
      FILTER (WHERE in_period AND account_kind='wallet'),''),'UTF8')),'hex') AS digest`}
  FROM journals
), page AS (
  SELECT id,${forStatement
    ? "CASE WHEN octet_length(kind)<=256 THEN kind END AS kind,to_char(posted_at AT TIME ZONE 'UTC','YYYY-MM-DD\"T\"HH24:MI:SS.US\"Z\"') AS posted_at"
    : 'kind,posted_at'},amount::text AS amount_cents,account_kind
  FROM journals WHERE in_period AND account_kind='wallet'
    AND ($2::uuid IS NULL OR id<$2) AND ($4::text IS NULL OR kind=$4)
    AND ($5::text IS NULL OR ($5='credit' AND amount>0) OR ($5='debit' AND amount<0))
    ${forStatement ? 'AND (SELECT journal_count::bigint FROM totals)<=$3' : ''}
  ORDER BY id DESC LIMIT $3
)
SELECT EXISTS(SELECT 1 FROM accounts WHERE kind='wallet') AS provisioned,
  coalesce((SELECT jsonb_agg(to_jsonb(p) ORDER BY id DESC) FROM page p),'[]'::jsonb) AS items,
  jsonb_build_object('openingCents',opening,'creditsCents',credits,'debitsCents',debits,
    'closingCents',closing,'withdrawalHoldCents',withdrawal,'complianceHoldCents',compliance,
    'journalCount',journal_count
    ${forStatement ? '' : `,'asOf',statement_timestamp(),
    'snapshot',encode(sha256(convert_to(jsonb_build_array($1::uuid,$6::date,$7::date,to_jsonb(t))::text,'UTF8')),'hex')`}
  ) AS summary FROM totals t`;

export const walletPeriodSql = walletPeriodQuery(false);
const walletStatementSql = walletPeriodQuery(true);

type PeriodTotals = {
  openingCents: string;
  creditsCents: string;
  debitsCents: string;
  closingCents: string;
  withdrawalHoldCents: string;
  complianceHoldCents: string;
  journalCount: string;
};
type StatementRow = {
  id: string;
  kind: string;
  posted_at: string;
  amount_cents: string;
  account_kind: 'wallet';
};
type BoundedStatementRow = Omit<StatementRow, 'kind'> & {kind: string | null};
type StatementPage = {
  items: StatementRow[];
  nextCursor: string | null;
  summary: PeriodTotals & {from: string; through: string; currency: 'USD'; asOf: string; snapshot: string};
};

function validDay(day: string) {
  return typeof day === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(day) && !day.startsWith('0000') &&
    Number.isFinite(Date.parse(day)) && new Date(day).toISOString().slice(0, 10) === day;
}

/** Internal A07 input. The caller supplies verified request context and dates only. */
export async function readWalletStatementPages(
  req: FastifyRequest, pool: Pool, verify: Verify, from: string, through: string
): Promise<StatementPage[]> {
  const principal = await identity(req, verify);
  if (!validDay(from) || !validDay(through) || from > through) throw new ApiError(400, 'invalid_request');

  return tx(pool, async client => {
    await client.query("SET LOCAL statement_timeout = '10s'");
    // Authorize using the same snapshot as the ledger read. Party and actor IDs
    // cannot come from the request payload or from an earlier authorization.
    const {rows: [owner]} = await client.query<{actor_id: string; party_id: string; as_of: string}>(`
      SELECT u.id AS actor_id,p.id AS party_id,
        to_char(statement_timestamp() AT TIME ZONE 'UTC','YYYY-MM-DD"T"HH24:MI:SS.US"Z"') AS as_of
      FROM users u JOIN parties p ON p.user_id=u.id
      WHERE u.oidc_issuer=$1 AND u.oidc_subject=$2
        AND u.account_type='customer' AND u.status='active' AND p.status='active'`,
    [principal.issuer, principal.subject]);
    if (!owner) throw new ApiError(403, 'customer_required');

    const {rows: [period]} = await client.query<{
      provisioned: boolean;
      items: BoundedStatementRow[];
      summary: PeriodTotals;
    }>(walletStatementSql, [owner.party_id, null, maxStatementRows, null, null, from, through]);
    if (!period?.provisioned) throw new ApiError(409, 'wallet_not_provisioned');
    const totals = period.summary;
    const items = period.items.filter((row): row is StatementRow => row.kind !== null);
    const count = BigInt(totals.journalCount);
    if (count > maxStatementRows || items.length !== period.items.length) {
      throw new ApiError(422, 'wallet_statement_limit_exceeded');
    }
    let credits = 0n;
    let debits = 0n;
    for (const row of items) {
      const amount = BigInt(row.amount_cents);
      if (amount > 0n) credits += amount;
      else debits -= amount;
    }
    if (BigInt(items.length) !== count || credits !== BigInt(totals.creditsCents) ||
        debits !== BigInt(totals.debitsCents) ||
        BigInt(totals.openingCents) + credits - debits !== BigInt(totals.closingCents)) {
      throw new ApiError(503, 'wallet_statement_inconsistent');
    }

    // Use complete projected content, including microsecond timestamps, so a
    // changed row cannot keep the same identity merely by preserving totals.
    const snapshot = createHash('sha256').update(JSON.stringify([
      'wallet-statement-v1', owner.actor_id, owner.party_id, from, through, 'USD',
      totals.openingCents, totals.creditsCents, totals.debitsCents, totals.closingCents,
      totals.withdrawalHoldCents, totals.complianceHoldCents, totals.journalCount,
      items.map(row => [row.id, row.kind, row.posted_at, row.amount_cents, row.account_kind])
    ])).digest('hex');
    const summary = {...totals, from, through, currency: 'USD' as const, asOf: owner.as_of, snapshot};
    const pages: StatementPage[] = [];
    // Split one complete query result into the existing exclusive UUID cursor
    // format. The empty statement still carries its opening and closing balance.
    for (let offset = 0; offset < Math.max(items.length, 1); offset += statementPageSize) {
      const page = items.slice(offset, offset + statementPageSize);
      const nextCursor = offset + page.length < items.length ? page[page.length - 1].id : null;
      pages.push({items: page, nextCursor, summary});
    }
    return pages;
  }, {readOnlySnapshot: true});
}
