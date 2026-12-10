# Financial engine data dictionary — nine tables
Canonical SQL in migration 004. Nullable unless NOT NULL or PK. Amounts USD cents.

## ledger_accounts
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
code text NOT NULL UNIQUE,
kind text NOT NULL CHECK (kind IN ('wallet','escrow','withdrawal_hold','compliance_hold','treasury','reserve','revenue','external')),
party_id uuid REFERENCES parties(id),
currency_code char(3) NOT NULL DEFAULT 'USD' CHECK(currency_code='USD'),
allow_negative boolean GENERATED ALWAYS AS (kind='external') STORED,
created_at timestamptz NOT NULL DEFAULT now(),
CHECK ((kind IN ('wallet','withdrawal_hold','compliance_hold'))=(party_id IS NOT NULL))
```

## ledger_transactions
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
kind text NOT NULL CHECK(length(btrim(kind))>0),
reference text,
idempotency_key text NOT NULL UNIQUE CHECK(length(idempotency_key) BETWEEN 1 AND 200),
request_payload jsonb NOT NULL,
memo text,
created_by uuid REFERENCES users(id),
reverses_transaction_id uuid UNIQUE REFERENCES ledger_transactions(id),
status text NOT NULL DEFAULT 'building' CHECK(status IN ('building','posted')),
created_at timestamptz NOT NULL DEFAULT now(),
posted_at timestamptz,
CHECK ((status='posted')=(posted_at IS NOT NULL))
```

## ledger_entries
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
transaction_id uuid NOT NULL REFERENCES ledger_transactions(id),
account_id uuid NOT NULL REFERENCES ledger_accounts(id),
amount_cents bigint NOT NULL CHECK(amount_cents<>0 AND amount_cents > '-9223372036854775808'::bigint),
created_at timestamptz NOT NULL DEFAULT now(),
UNIQUE(transaction_id,account_id)
```

## fund_holds
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
party_id uuid NOT NULL REFERENCES parties(id),
hold_type text NOT NULL CHECK(hold_type IN ('withdrawal','compliance')),
amount_cents bigint NOT NULL CHECK(amount_cents>0),
wallet_account_id uuid NOT NULL REFERENCES ledger_accounts(id),
hold_account_id uuid NOT NULL REFERENCES ledger_accounts(id),
hold_transaction_id uuid NOT NULL UNIQUE REFERENCES ledger_transactions(id),
resolution_transaction_id uuid UNIQUE REFERENCES ledger_transactions(id),
status text NOT NULL DEFAULT 'held' CHECK(status IN ('held','released','consumed')),
reason text NOT NULL,
created_at timestamptz NOT NULL DEFAULT now(),
resolved_at timestamptz,
CHECK(wallet_account_id<>hold_account_id),
CHECK ((status='held')=(resolution_transaction_id IS NULL AND resolved_at IS NULL)),
CHECK (status='held' OR (resolution_transaction_id IS NOT NULL AND resolved_at IS NOT NULL))
```

## ledger_reconciliations
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
kind text NOT NULL CHECK(kind IN ('internal','external')),
status text NOT NULL CHECK(status IN ('matched','exception')),
as_of timestamptz NOT NULL,
report jsonb NOT NULL CHECK(jsonb_typeof(report)='object'),
performed_by uuid REFERENCES users(id),
created_at timestamptz NOT NULL DEFAULT now()
```

## payment_requests
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
party_id uuid NOT NULL REFERENCES parties(id),
provider_code text NOT NULL CHECK(length(btrim(provider_code))>0),
merchant_reference text NOT NULL UNIQUE,
amount_cents bigint NOT NULL CHECK(amount_cents>0),
currency_code char(3) NOT NULL DEFAULT 'USD' CHECK(currency_code='USD'),
status text NOT NULL DEFAULT 'pending' CHECK(status IN ('pending','processing','credited','failed','expired','review')),
created_at timestamptz NOT NULL DEFAULT now(),
expires_at timestamptz,
version integer NOT NULL DEFAULT 1 CHECK(version>0)
```

## payment_transactions
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
payment_request_id uuid NOT NULL REFERENCES payment_requests(id),
provider_code text NOT NULL,
provider_transaction_ref text NOT NULL,
amount_cents bigint NOT NULL CHECK(amount_cents>0),
fee_cents bigint NOT NULL DEFAULT 0 CHECK(fee_cents>=0),
currency_code char(3) NOT NULL DEFAULT 'USD' CHECK(currency_code='USD'),
status text NOT NULL CHECK(status IN ('confirmed','credited','review','failed')),
ledger_transaction_id uuid UNIQUE REFERENCES ledger_transactions(id),
confirmed_at timestamptz,
created_at timestamptz NOT NULL DEFAULT now(),
UNIQUE(provider_code,provider_transaction_ref),
CHECK ((status='credited')=(ledger_transaction_id IS NOT NULL))
```

## payment_webhook_events
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
provider_code text NOT NULL,
provider_event_id text NOT NULL,
payload_hash char(64) NOT NULL CHECK(payload_hash ~ '^[0-9a-f]{64}$'),
payload_encrypted bytea,
encryption_key_id text,
signature_verified boolean NOT NULL CHECK(signature_verified),
status text NOT NULL DEFAULT 'received' CHECK(status IN ('received','processed','review','failed')),
payment_transaction_id uuid REFERENCES payment_transactions(id),
received_at timestamptz NOT NULL DEFAULT now(),
processed_at timestamptz,
UNIQUE(provider_code,provider_event_id),
CHECK(payload_encrypted IS NULL OR encryption_key_id IS NOT NULL)
```

## withdrawals
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
party_id uuid NOT NULL REFERENCES parties(id),
bank_account_id uuid NOT NULL REFERENCES party_bank_accounts(id),
amount_cents bigint NOT NULL CHECK(amount_cents>0),
currency_code char(3) NOT NULL DEFAULT 'USD' CHECK(currency_code='USD'),
destination_snapshot_encrypted bytea NOT NULL,
encryption_key_id text NOT NULL,
destination_hash char(64) NOT NULL CHECK(destination_hash ~ '^[0-9a-f]{64}$'),
fund_hold_id uuid NOT NULL UNIQUE REFERENCES fund_holds(id),
status text NOT NULL DEFAULT 'pending' CHECK(status IN ('pending','approved','rejected','processing','paid','failed','review','cancelled')),
requested_by uuid NOT NULL REFERENCES users(id),
approval_reference uuid REFERENCES approval_requests(id) CHECK(approval_reference IS NULL),
provider_code text,
provider_payout_ref text,
created_at timestamptz NOT NULL DEFAULT now(),
version integer NOT NULL DEFAULT 1 CHECK(version>0),
UNIQUE(provider_code,provider_payout_ref)
```
