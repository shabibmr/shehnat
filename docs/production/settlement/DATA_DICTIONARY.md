# Settlement data dictionary — four tables
Canonical migration 007. Nullable unless NOT NULL or PK; all financial amounts USD cents.

## settlements
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
listing_id uuid NOT NULL UNIQUE REFERENCES listings(id),
listing_version_id uuid NOT NULL,
status text NOT NULL DEFAULT 'draft' CHECK(status IN ('draft','submitted','returned','approved','posted')),
current_revision integer NOT NULL DEFAULT 0 CHECK(current_revision>=0),
approved_version_id uuid,
ledger_transaction_id uuid UNIQUE REFERENCES ledger_transactions(id),
created_by uuid NOT NULL REFERENCES users(id),
created_at timestamptz NOT NULL DEFAULT now(),
posted_at timestamptz,
version integer NOT NULL DEFAULT 1 CHECK(version>0),
FOREIGN KEY(listing_version_id,listing_id) REFERENCES listing_versions(id,listing_id),
UNIQUE(id,listing_id),
CHECK ((status='posted')=(ledger_transaction_id IS NOT NULL AND posted_at IS NOT NULL)),
CHECK (status IN ('draft','submitted','returned') OR approved_version_id IS NOT NULL)
```

## settlement_versions
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
settlement_id uuid NOT NULL,
listing_id uuid NOT NULL,
revision integer NOT NULL CHECK(revision>0),
financial_rule_version_id uuid NOT NULL REFERENCES financial_rule_versions(id),
calculation_version text NOT NULL,
capital_cents bigint NOT NULL CHECK(capital_cents>0),
paid_cost_cents bigint NOT NULL CHECK(paid_cost_cents>=0),
received_sale_cents bigint NOT NULL CHECK(received_sale_cents>=0),
gross_cents bigint NOT NULL,
fee_cents bigint NOT NULL CHECK(fee_cents>=0),
net_cents bigint NOT NULL,
manager_share_cents bigint NOT NULL CHECK(manager_share_cents>=0),
pool_cents bigint NOT NULL,
escrow_balance_cents bigint NOT NULL CHECK(escrow_balance_cents>=0),
treasury_profit_cents bigint NOT NULL DEFAULT 0,
shareholder_share_cents bigint NOT NULL DEFAULT 0 CHECK(shareholder_share_cents>=0),
reserve_share_cents bigint NOT NULL DEFAULT 0 CHECK(reserve_share_cents>=0),
input_snapshot jsonb NOT NULL CHECK(jsonb_typeof(input_snapshot)='object'),
input_hash char(64) NOT NULL CHECK(input_hash ~ '^[0-9a-f]{64}$'),
proposed_by uuid NOT NULL REFERENCES users(id),
created_at timestamptz NOT NULL DEFAULT now(),
FOREIGN KEY(settlement_id,listing_id) REFERENCES settlements(id,listing_id),
UNIQUE(settlement_id,revision),
UNIQUE(id,settlement_id),
UNIQUE(id,listing_id),
CHECK(gross_cents::numeric=received_sale_cents::numeric-paid_cost_cents),
CHECK(net_cents::numeric=gross_cents::numeric-fee_cents),
CHECK(pool_cents::numeric=net_cents::numeric-manager_share_cents),
CHECK(fee_cents<=greatest(gross_cents,0)),
CHECK(manager_share_cents<=greatest(net_cents,0)),
CHECK(escrow_balance_cents::numeric=capital_cents::numeric+gross_cents),
CHECK(pool_cents::numeric>=-capital_cents::numeric),
CHECK(shareholder_share_cents::numeric+reserve_share_cents<=greatest(treasury_profit_cents,0))
```

## settlement_allocations
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
settlement_version_id uuid NOT NULL,
listing_id uuid NOT NULL,
contribution_id uuid NOT NULL,
capital_cents bigint NOT NULL CHECK(capital_cents>0),
profit_loss_cents bigint NOT NULL,
payout_cents bigint NOT NULL CHECK(payout_cents>=0),
created_at timestamptz NOT NULL DEFAULT now(),
FOREIGN KEY(settlement_version_id,listing_id) REFERENCES settlement_versions(id,listing_id),
FOREIGN KEY(contribution_id,listing_id) REFERENCES contributions(id,listing_id),
UNIQUE(settlement_version_id,contribution_id),
UNIQUE(id,settlement_version_id),
CHECK(payout_cents::numeric=capital_cents::numeric+profit_loss_cents)
```

## settlement_distributions
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
settlement_version_id uuid NOT NULL REFERENCES settlement_versions(id),
allocation_id uuid,
distribution_kind text NOT NULL CHECK(distribution_kind IN ('capital_and_result','treasury_capital_and_result','manager_share','service_fee','shareholder_share','reserve_share')),
beneficiary_party_id uuid REFERENCES parties(id),
destination_account_id uuid NOT NULL REFERENCES ledger_accounts(id),
amount_cents bigint NOT NULL CHECK(amount_cents>0),
created_at timestamptz NOT NULL DEFAULT now(),
FOREIGN KEY(allocation_id,settlement_version_id) REFERENCES settlement_allocations(id,settlement_version_id),
CHECK((distribution_kind IN ('capital_and_result','treasury_capital_and_result'))=(allocation_id IS NOT NULL)),
CHECK((distribution_kind IN ('capital_and_result','manager_share','shareholder_share'))=(beneficiary_party_id IS NOT NULL))
```
