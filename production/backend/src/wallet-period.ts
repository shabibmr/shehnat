// Compute the statement and the filtered page in the same PostgreSQL snapshot.
// Ledger balances are the sum of signed entries on posted journals (migration 004).
// An actor may have several entries in one journal, so net them before counting
// credits and debits. Holds have separate accounts and never enter wallet totals.
export const walletPeriodSql = `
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
    count(*) FILTER (WHERE account_kind='wallet' AND in_period)::text AS journal_count,
    encode(sha256(convert_to(coalesce(string_agg(id::text,',' ORDER BY id)
      FILTER (WHERE in_period AND account_kind='wallet'),''),'UTF8')),'hex') AS digest
  FROM journals
), page AS (
  SELECT id,kind,posted_at,amount::text AS amount_cents,account_kind
  FROM journals WHERE in_period AND account_kind='wallet'
    AND ($2::uuid IS NULL OR id<$2) AND ($4::text IS NULL OR kind=$4)
    AND ($5::text IS NULL OR ($5='credit' AND amount>0) OR ($5='debit' AND amount<0))
  ORDER BY id DESC LIMIT $3
)
SELECT EXISTS(SELECT 1 FROM accounts WHERE kind='wallet') AS provisioned,
  coalesce((SELECT jsonb_agg(to_jsonb(p) ORDER BY id DESC) FROM page p),'[]'::jsonb) AS items,
  jsonb_build_object('openingCents',opening,'creditsCents',credits,'debitsCents',debits,
    'closingCents',closing,'withdrawalHoldCents',withdrawal,'complianceHoldCents',compliance,
    'journalCount',journal_count,'asOf',statement_timestamp(),
    'snapshot',encode(sha256(convert_to(jsonb_build_array($1::uuid,$6::date,$7::date,to_jsonb(t))::text,'UTF8')),'hex')
  ) AS summary FROM totals t`;
