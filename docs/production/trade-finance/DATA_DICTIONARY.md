# Trade finance data dictionary — nine tables
Canonical migration 006; nullable unless NOT NULL or PK. USD cents.

## funding_requests
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
listing_id uuid NOT NULL REFERENCES listings(id),
listing_version_id uuid NOT NULL,
request_type text NOT NULL CHECK(request_type IN ('waiver_stand_in','overdue_fill','overrun_fill')),
amount_cents bigint NOT NULL CHECK(amount_cents>0),
reason text NOT NULL CHECK(length(btrim(reason))>0),
requested_by uuid NOT NULL REFERENCES users(id),
status text NOT NULL DEFAULT 'proposed' CHECK(status IN ('proposed','approved','rejected','executed','cancelled')),
approval_request_id uuid REFERENCES approval_requests(id) CHECK(approval_request_id IS NULL),
created_at timestamptz NOT NULL DEFAULT now(),
FOREIGN KEY(listing_version_id,listing_id) REFERENCES listing_versions(id,listing_id),
UNIQUE(id,listing_id)
```

## contributions
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
listing_id uuid NOT NULL REFERENCES listings(id),
listing_version_id uuid NOT NULL,
source text NOT NULL CHECK(source IN ('investor','manager','treasury')),
party_id uuid REFERENCES parties(id),
funding_request_id uuid UNIQUE,
source_account_id uuid NOT NULL REFERENCES ledger_accounts(id),
amount_cents bigint NOT NULL CHECK(amount_cents>0),
ledger_transaction_id uuid NOT NULL UNIQUE REFERENCES ledger_transactions(id),
created_by uuid NOT NULL REFERENCES users(id),
created_at timestamptz NOT NULL DEFAULT now(),
FOREIGN KEY(listing_version_id,listing_id) REFERENCES listing_versions(id,listing_id),
FOREIGN KEY(funding_request_id,listing_id) REFERENCES funding_requests(id,listing_id),
CHECK ((source='treasury')=(party_id IS NULL)),
CHECK ((source='treasury')=(funding_request_id IS NOT NULL)),
UNIQUE(id,listing_id)
```

## contribution_refunds
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
contribution_id uuid NOT NULL UNIQUE,
listing_id uuid NOT NULL REFERENCES listings(id),
amount_cents bigint NOT NULL CHECK(amount_cents>0),
ledger_transaction_id uuid NOT NULL UNIQUE REFERENCES ledger_transactions(id),
reason text NOT NULL CHECK(length(btrim(reason))>0),
created_by uuid NOT NULL REFERENCES users(id),
created_at timestamptz NOT NULL DEFAULT now(),
FOREIGN KEY(contribution_id,listing_id) REFERENCES contributions(id,listing_id)
```

## shipment_expenses
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
shipment_id uuid NOT NULL REFERENCES shipments(id),
step_id uuid REFERENCES shipment_steps(id),
category_id uuid NOT NULL REFERENCES expense_categories(id),
expense_kind text NOT NULL CHECK(expense_kind IN ('goods','step','unplanned')),
description text NOT NULL CHECK(length(btrim(description))>0),
planned_amount_cents bigint NOT NULL DEFAULT 0 CHECK(planned_amount_cents>=0),
actual_amount_cents bigint CHECK(actual_amount_cents>0),
status text NOT NULL DEFAULT 'planned' CHECK(status IN ('planned','proposed','approved','rejected','closed','cancelled')),
approval_request_id uuid REFERENCES approval_requests(id) CHECK(approval_request_id IS NULL),
created_by uuid NOT NULL REFERENCES users(id),
created_at timestamptz NOT NULL DEFAULT now(),
version integer NOT NULL DEFAULT 1 CHECK(version>0),
CHECK ((expense_kind='step')=(step_id IS NOT NULL)),
CHECK (expense_kind<>'unplanned' OR planned_amount_cents=0),
UNIQUE(id,shipment_id)
```

## expense_payments
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
expense_id uuid NOT NULL REFERENCES shipment_expenses(id),
amount_cents bigint NOT NULL CHECK(amount_cents>0),
external_account_id uuid NOT NULL REFERENCES ledger_accounts(id),
ledger_transaction_id uuid NOT NULL UNIQUE REFERENCES ledger_transactions(id),
payment_reference text NOT NULL CHECK(length(btrim(payment_reference))>0),
paid_at timestamptz NOT NULL,
created_by uuid NOT NULL REFERENCES users(id),
created_at timestamptz NOT NULL DEFAULT now()
```

## shipment_sales
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
shipment_id uuid NOT NULL REFERENCES shipments(id),
sale_kind text NOT NULL CHECK(sale_kind IN ('original','resale','salvage','insurance')),
buyer_party_id uuid REFERENCES parties(id),
buyer_name text,
buyer_country_id uuid REFERENCES countries(id),
invoice_reference text,
amount_cents bigint NOT NULL CHECK(amount_cents>0),
status text NOT NULL DEFAULT 'proposed' CHECK(status IN ('proposed','confirmed','void')),
created_by uuid NOT NULL REFERENCES users(id),
created_at timestamptz NOT NULL DEFAULT now(),
CHECK (sale_kind IN ('insurance','salvage') OR (buyer_country_id IS NOT NULL AND (buyer_party_id IS NOT NULL OR length(btrim(coalesce(buyer_name,'')))>0))),
UNIQUE(id,shipment_id)
```

## shipment_sale_receipts
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
sale_id uuid NOT NULL,
shipment_id uuid NOT NULL REFERENCES shipments(id),
amount_cents bigint NOT NULL CHECK(amount_cents>0),
external_account_id uuid NOT NULL REFERENCES ledger_accounts(id),
ledger_transaction_id uuid NOT NULL UNIQUE REFERENCES ledger_transactions(id),
receipt_reference text NOT NULL CHECK(length(btrim(receipt_reference))>0),
received_at timestamptz NOT NULL,
created_by uuid NOT NULL REFERENCES users(id),
created_at timestamptz NOT NULL DEFAULT now(),
FOREIGN KEY(sale_id,shipment_id) REFERENCES shipment_sales(id,shipment_id),
UNIQUE(id,shipment_id)
```

## sale_proceeds_utilizations
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
receipt_id uuid NOT NULL REFERENCES shipment_sale_receipts(id),
target_expense_id uuid NOT NULL REFERENCES shipment_expenses(id),
amount_cents bigint NOT NULL CHECK(amount_cents>0),
reason text NOT NULL CHECK(length(btrim(reason))>0),
requested_by uuid NOT NULL REFERENCES users(id),
status text NOT NULL DEFAULT 'proposed' CHECK(status IN ('proposed','approved','rejected','consumed','cancelled')),
approval_request_id uuid REFERENCES approval_requests(id) CHECK(approval_request_id IS NULL),
created_at timestamptz NOT NULL DEFAULT now()
```

## shipment_resolutions
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
shipment_id uuid NOT NULL REFERENCES shipments(id),
resolution_type text NOT NULL CHECK(resolution_type IN ('write_off','resale')),
reason text NOT NULL CHECK(length(btrim(reason))>0),
replacement_sale_id uuid,
requested_by uuid NOT NULL REFERENCES users(id),
status text NOT NULL DEFAULT 'proposed' CHECK(status IN ('proposed','approved','rejected','executed','cancelled')),
approval_request_id uuid REFERENCES approval_requests(id) CHECK(approval_request_id IS NULL),
created_at timestamptz NOT NULL DEFAULT now(),
FOREIGN KEY(replacement_sale_id,shipment_id) REFERENCES shipment_sales(id,shipment_id),
CHECK ((resolution_type='resale')=(replacement_sale_id IS NOT NULL))
```
