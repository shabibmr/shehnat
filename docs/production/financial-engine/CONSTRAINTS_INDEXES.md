# Constraints and indexes
- `CREATE UNIQUE INDEX uq_party_ledger_kind ON ledger_accounts(party_id,kind) WHERE party_id IS NOT NULL`
- `CREATE UNIQUE INDEX uq_platform_ledger_kind ON ledger_accounts(kind) WHERE kind IN ('treasury','reserve','revenue')`
- `CREATE INDEX ix_ledger_entries_account ON ledger_entries(account_id,transaction_id)`
- `CREATE INDEX ix_ledger_txn_posted ON ledger_transactions(posted_at,id)`
- `CREATE INDEX ix_holds_party ON fund_holds(party_id,status)`
- `CREATE INDEX ix_recon_time ON ledger_reconciliations(kind,as_of)`
- `CREATE INDEX ix_payment_request_party ON payment_requests(party_id,status,created_at)`
- `CREATE UNIQUE INDEX uq_payment_credited_once ON payment_transactions(payment_request_id) WHERE status='credited'`
- `CREATE INDEX ix_webhook_queue ON payment_webhook_events(status,received_at)`
- `CREATE INDEX ix_withdrawals_queue ON withdrawals(status,created_at)`
- `CREATE INDEX ix_withdrawals_party ON withdrawals(party_id,created_at)`
Ledger header state and entry append guards; deferred balance/posted constraints; SECURITY DEFINER posting function with account locks, canonical idempotency, exact reversal. Hold journal matching and immutable resolution; external-only withdrawal consumption. Payment credit and withdrawal decisions gated. Application privilege configuration, hold-to-ledger global reconciliation, eligibility, provider signature verification, payment amount/reference matching and business atomicity remain mandatory service controls. Escrow account identity cannot be fully constrained until listings exist. No direct SQL runtime testing yet.
