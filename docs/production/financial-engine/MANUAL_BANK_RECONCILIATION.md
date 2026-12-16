# Daily bank-to-ledger reconciliation (manual bank route)

Part of MB-46. Applies while money moves by the manual route of [ADR 0025](../../adr/0025-manual-bank-money-movement.md).

**Who:** a finance user or the owner who did not record that day's entries.
**When:** every banking day, for the previous banking day, once per company receiving account.
**Needs:** the bank statement, and read-only SQL access to the database.

Set the account and day first:

```sql
\set account 'THE-ACCOUNT-REF'
\set day '2026-01-31'
```

## 1. Money in

Every incoming line on the statement must appear exactly once below, with the same reference and amount.

```sql
SELECT bank_reference, payer_name, amount_cents,
       CASE WHEN reversed_at IS NOT NULL THEN 'reversed' ELSE status END AS state
FROM manual_topups
WHERE receiving_account_ref = :'account' AND received_on = :'day'
ORDER BY bank_reference;
```

- `approved`: the Wallet was credited.
- `pending`: waiting for a second person. Decide it today.
- `rejected` or `reversed`: no Wallet holds this money. It must be recorded again correctly, or returned to the sender. Note which.
- A statement line that is not listed may be a Shipment receipt. Check it:

```sql
SELECT normalized_reference FROM external_incoming_payment_claims
WHERE account_namespace = :'account' AND source_kind = 'shipment_receipt';
```

- A line in neither list is unrecorded money. Record it, or return it if the payer is a third party.

## 2. Money out

Every outgoing Withdrawal line on the statement must appear exactly once.

```sql
SELECT p.bank_reference, w.amount_cents, w.status, p.sent_on, p.failed_at IS NOT NULL AS failure_reported
FROM withdrawal_payouts p JOIN withdrawals w ON w.id = p.withdrawal_id
WHERE p.sent_on = :'day'
ORDER BY p.bank_reference;
```

These rows do not say which company account paid. With more than one account, match across all their statements.

- `paid`: confirmed.
- `processing`: sent, not yet confirmed. Confirm it, or report the failure.
- `failed`: the Wallet got the money back, so the statement must show it returned or never leaving.

## 3. Open claims

A claim with no recorded transfer may mean money left the bank and was not written down.

```sql
SELECT w.id, w.amount_cents, p.claimed_at
FROM withdrawal_payouts p JOIN withdrawals w ON w.id = p.withdrawal_id
WHERE p.sent_by IS NULL
ORDER BY p.claimed_at;
```

Ask the claimant. Either record the transfer or release the claim the same day.

## 4. Ledger

Both queries must return no rows.

```sql
SELECT transaction_id FROM ledger_entries GROUP BY transaction_id HAVING sum(amount_cents) <> 0;

SELECT a.id, a.kind, b.balance_cents FROM ledger_accounts a JOIN ledger_balances b ON b.account_id = a.id
WHERE a.kind IN ('wallet', 'withdrawal_hold') AND b.balance_cents < 0;
```

The existing unified diagnostic can also be run by an authorized operator from the built backend. Use a separately provisioned read-only connection and existing private report directory, not an application runtime credential:

```sh
cd production/backend
npm run build
node scripts/reconcile-financial.mjs /private/operator-reports
```

Set `SHEHNAT_RECONCILIATION_DATABASE_URL` securely in the operator environment. Exit 0 means no reported exceptions within the bounded diagnostic; exit 2 means exceptions or truncation; exit 1 means usage or generation failed. The local report uses the existing atomic no-overwrite writer and records its SHA-256. It always has partial coverage and `releaseCertified: false`. Do not publish the file to customers. This does not read external statements, prove payment finality, replace signed daily reconciliation or activate financial gates. No staging execution is claimed.

## 5. Record the result

Note the date, account, statement totals in and out, and every unmatched line with what was done. The person who did it signs.

A difference that cannot be explained the same day goes to the owner, and `finance.manual_bank_enabled` is turned off until it is.
