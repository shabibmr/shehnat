# Trade data dictionary — 15 tables
Canonical SQL migration 005; additionally ledger_accounts.listing_id typed FK. Nullable unless NOT NULL or PK.

## listings
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
manager_party_id uuid NOT NULL REFERENCES parties(id),
listing_number text NOT NULL UNIQUE,
status text NOT NULL DEFAULT 'draft' CHECK(status IN ('draft','in_review','rejected','awaiting_terms','approved','live','withdrawn','cancelled','completed')),
current_revision integer NOT NULL DEFAULT 0 CHECK(current_revision>=0),
approved_version_id uuid,
created_by uuid NOT NULL REFERENCES users(id),
created_at timestamptz NOT NULL DEFAULT now(),
live_at timestamptz,
completed_at timestamptz,
version integer NOT NULL DEFAULT 1 CHECK(version>0),
CHECK(status NOT IN ('approved','live','completed') OR approved_version_id IS NOT NULL)
```

## listing_versions
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
listing_id uuid NOT NULL REFERENCES listings(id),
revision integer NOT NULL CHECK(revision>0),
name text NOT NULL CHECK(length(btrim(name))>0),
category_id uuid NOT NULL REFERENCES product_categories(id),
origin_country_id uuid NOT NULL REFERENCES countries(id),
destination_country_id uuid NOT NULL REFERENCES countries(id),
manager_capital_pct numeric(7,4) NOT NULL CHECK(manager_capital_pct BETWEEN 20 AND 90),
investor_profit_pct numeric(7,4) NOT NULL CHECK(investor_profit_pct BETWEEN 40 AND 95),
minimum_investment_cents bigint NOT NULL CHECK(minimum_investment_cents>0),
funding_target_cents bigint NOT NULL CHECK(funding_target_cents BETWEEN 100000 AND 1000000000),
expected_sale_cents bigint NOT NULL CHECK(expected_sale_cents>0),
cycle_days integer NOT NULL CHECK(cycle_days BETWEEN 1 AND 365),
product_certificate text,
financial_rule_version_id uuid NOT NULL REFERENCES financial_rule_versions(id),
terms_snapshot jsonb NOT NULL CHECK(jsonb_typeof(terms_snapshot)='object'),
created_by uuid NOT NULL REFERENCES users(id),
created_at timestamptz NOT NULL DEFAULT now(),
UNIQUE(listing_id,revision),
UNIQUE(id,listing_id),
CHECK(origin_country_id<>destination_country_id),
CHECK(minimum_investment_cents<=funding_target_cents)
```

## listing_parties
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
listing_version_id uuid NOT NULL REFERENCES listing_versions(id),
role_code text NOT NULL CHECK(role_code IN ('manager','buyer','supplier')),
party_id uuid REFERENCES parties(id),
counterparty_name text,
country_id uuid REFERENCES countries(id),
is_shareholder boolean NOT NULL DEFAULT false,
created_at timestamptz NOT NULL DEFAULT now(),
CHECK(party_id IS NOT NULL OR length(btrim(coalesce(counterparty_name,'')))>0),
CHECK(NOT is_shareholder OR party_id IS NOT NULL)
```

## listing_status_history
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
listing_id uuid NOT NULL REFERENCES listings(id),
previous_status text,
new_status text NOT NULL,
actor_id uuid REFERENCES users(id),
reason text,
created_at timestamptz NOT NULL DEFAULT now()
```

## listing_deposit_waivers
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
listing_version_id uuid NOT NULL UNIQUE REFERENCES listing_versions(id),
buyer_party_id uuid NOT NULL REFERENCES parties(id),
stand_in_pct numeric(7,4) NOT NULL CHECK(stand_in_pct>0 AND stand_in_pct<=100),
reason text NOT NULL CHECK(length(btrim(reason))>0),
requested_by uuid NOT NULL REFERENCES users(id),
created_at timestamptz NOT NULL DEFAULT now()
```

## listing_market_assessments
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
listing_version_id uuid NOT NULL REFERENCES listing_versions(id),
assessed_by uuid NOT NULL REFERENCES users(id),
market_price_cents bigint CHECK(market_price_cents>0),
assessment text NOT NULL CHECK(length(btrim(assessment))>0),
outcome text NOT NULL CHECK(outcome IN ('acceptable','unacceptable','review')),
created_at timestamptz NOT NULL DEFAULT now()
```

## shipments
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
listing_version_id uuid NOT NULL REFERENCES listing_versions(id),
shipment_number integer NOT NULL CHECK(shipment_number>0),
name text NOT NULL,
planned_start_days integer NOT NULL DEFAULT 0 CHECK(planned_start_days BETWEEN 0 AND 365),
expected_goods_cost_cents bigint NOT NULL CHECK(expected_goods_cost_cents>0),
expected_sale_cents bigint NOT NULL CHECK(expected_sale_cents>0),
container_description text,
created_at timestamptz NOT NULL DEFAULT now(),
UNIQUE(listing_version_id,shipment_number)
```

## shipment_items
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
shipment_id uuid NOT NULL REFERENCES shipments(id),
description text NOT NULL,
quantity numeric(18,6) NOT NULL CHECK(quantity>0),
unit text NOT NULL,
created_at timestamptz NOT NULL DEFAULT now()
```

## shipment_stages
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
stage_no integer NOT NULL UNIQUE CHECK(stage_no BETWEEN 0 AND 6),
code text NOT NULL UNIQUE,
name text NOT NULL
```

## shipment_stage_history
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
shipment_id uuid NOT NULL REFERENCES shipments(id),
stage_id uuid NOT NULL REFERENCES shipment_stages(id),
created_at timestamptz NOT NULL DEFAULT now(),
UNIQUE(shipment_id,stage_id)
```

## step_templates
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
code text NOT NULL,
revision integer NOT NULL CHECK(revision>0),
name text NOT NULL,
status text NOT NULL DEFAULT 'draft' CHECK(status IN ('draft','published','retired')),
created_at timestamptz NOT NULL DEFAULT now(),
UNIQUE(code,revision)
```

## step_template_items
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
template_id uuid NOT NULL REFERENCES step_templates(id),
sequence_no integer NOT NULL CHECK(sequence_no>0),
name text NOT NULL,
planned_duration_days integer NOT NULL CHECK(planned_duration_days>=0),
stage_id uuid REFERENCES shipment_stages(id),
verification_required boolean NOT NULL DEFAULT false,
UNIQUE(template_id,sequence_no)
```

## shipment_steps
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
shipment_id uuid NOT NULL REFERENCES shipments(id),
template_item_id uuid REFERENCES step_template_items(id),
sequence_no integer NOT NULL CHECK(sequence_no>0),
name text NOT NULL,
owner_kind text NOT NULL CHECK(owner_kind IN ('manager','operations')),
owner_user_id uuid REFERENCES users(id),
planned_duration_days integer NOT NULL CHECK(planned_duration_days>=0),
planned_cost_cents bigint NOT NULL DEFAULT 0 CHECK(planned_cost_cents>=0),
stage_id uuid REFERENCES shipment_stages(id),
verification_required boolean NOT NULL DEFAULT false,
status text NOT NULL DEFAULT 'pending' CHECK(status IN ('pending','in_progress','done','verified','skipped')),
completed_by uuid REFERENCES users(id),
completed_at timestamptz,
verified_by uuid REFERENCES users(id),
verified_at timestamptz,
skip_reason text,
created_at timestamptz NOT NULL DEFAULT now(),
UNIQUE(shipment_id,sequence_no),
CHECK(status NOT IN ('done','verified') OR (completed_by IS NOT NULL AND completed_at IS NOT NULL)),
CHECK(status<>'verified' OR (verified_by IS NOT NULL AND verified_at IS NOT NULL)),
CHECK(status<>'skipped' OR length(btrim(coalesce(skip_reason,'')))>0)
```

## shipment_step_requirements
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
step_id uuid NOT NULL REFERENCES shipment_steps(id),
document_type text NOT NULL,
required boolean NOT NULL DEFAULT true,
UNIQUE(step_id,document_type)
```

## shipment_plan_changes
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
shipment_id uuid NOT NULL REFERENCES shipments(id),
requested_by uuid NOT NULL REFERENCES users(id),
reason text NOT NULL CHECK(length(btrim(reason))>0),
before_snapshot jsonb NOT NULL CHECK(jsonb_typeof(before_snapshot)='object'),
after_snapshot jsonb NOT NULL CHECK(jsonb_typeof(after_snapshot)='object'),
changes_cost boolean NOT NULL,
status text NOT NULL DEFAULT 'proposed' CHECK(status='proposed'),
created_at timestamptz NOT NULL DEFAULT now()
```
