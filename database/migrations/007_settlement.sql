BEGIN;
SET LOCAL search_path=public,pg_catalog;
CREATE TABLE settlements (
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
);

CREATE TABLE settlement_versions (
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
);

CREATE TABLE settlement_allocations (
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
);

CREATE TABLE settlement_distributions (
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
);
CREATE INDEX ix_settlements_status ON settlements(status,created_at);
CREATE INDEX ix_settlement_allocations_contribution ON settlement_allocations(contribution_id);
CREATE INDEX ix_settlement_distributions_version ON settlement_distributions(settlement_version_id);
CREATE UNIQUE INDEX uq_settlement_allocation_distribution ON settlement_distributions(allocation_id) WHERE allocation_id IS NOT NULL;
CREATE INDEX ix_settlement_beneficiary ON settlement_distributions(beneficiary_party_id);

ALTER TABLE settlements ADD CONSTRAINT fk_settlement_approved_version FOREIGN KEY(approved_version_id,id) REFERENCES settlement_versions(id,settlement_id);
-- No approval or posting adapter exists yet. Fail closed until a reviewed activation migration.
CREATE FUNCTION settlement_guard_state() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF NEW.status<>'draft' OR NEW.approved_version_id IS NOT NULL OR NEW.ledger_transaction_id IS NOT NULL OR NEW.posted_at IS NOT NULL THEN RAISE EXCEPTION 'settlement approval and execution disabled'; END IF;
 IF TG_OP='UPDATE' AND (OLD.listing_id<>NEW.listing_id OR OLD.listing_version_id<>NEW.listing_version_id OR OLD.created_by<>NEW.created_by) THEN RAISE EXCEPTION 'settlement identity immutable'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER guard_settlement BEFORE INSERT OR UPDATE ON settlements FOR EACH ROW EXECUTE FUNCTION settlement_guard_state();
CREATE TRIGGER immutable_settlement_delete BEFORE DELETE ON settlements FOR EACH ROW EXECUTE FUNCTION common_reject_mutation();
CREATE TRIGGER immutable_settlement_versions BEFORE UPDATE OR DELETE ON settlement_versions FOR EACH ROW EXECUTE FUNCTION common_reject_mutation();
CREATE TRIGGER immutable_settlement_allocations BEFORE UPDATE OR DELETE ON settlement_allocations FOR EACH ROW EXECUTE FUNCTION common_reject_mutation();
CREATE TRIGGER immutable_settlement_distributions BEFORE UPDATE OR DELETE ON settlement_distributions FOR EACH ROW EXECUTE FUNCTION common_reject_mutation();
CREATE FUNCTION settlement_guard_allocation() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE c contributions%ROWTYPE; v settlement_versions%ROWTYPE;
BEGIN
 SELECT * INTO c FROM contributions WHERE id=NEW.contribution_id;
 SELECT * INTO v FROM settlement_versions WHERE id=NEW.settlement_version_id;
 IF c.amount_cents IS DISTINCT FROM NEW.capital_cents OR c.listing_version_id IS DISTINCT FROM (SELECT listing_version_id FROM settlements WHERE id=v.settlement_id) OR EXISTS(SELECT 1 FROM contribution_refunds WHERE contribution_id=c.id) THEN RAISE EXCEPTION 'allocation capital/version mismatch or refunded contribution'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER guard_allocation BEFORE INSERT ON settlement_allocations FOR EACH ROW EXECUTE FUNCTION settlement_guard_allocation();
CREATE FUNCTION settlement_guard_distribution() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE a ledger_accounts%ROWTYPE; al settlement_allocations%ROWTYPE; c contributions%ROWTYPE; manager uuid;
BEGIN
 SELECT * INTO a FROM ledger_accounts WHERE id=NEW.destination_account_id;
 IF NEW.distribution_kind IN ('capital_and_result','manager_share','shareholder_share') THEN
   IF a.kind NOT IN ('wallet','compliance_hold') OR a.party_id IS DISTINCT FROM NEW.beneficiary_party_id THEN RAISE EXCEPTION 'beneficiary account mismatch'; END IF;
 ELSIF (NEW.distribution_kind='treasury_capital_and_result' AND a.kind<>'treasury') OR (NEW.distribution_kind='service_fee' AND a.kind<>'revenue') OR (NEW.distribution_kind='reserve_share' AND a.kind<>'reserve') THEN RAISE EXCEPTION 'platform account mismatch';
 END IF;
 IF NEW.allocation_id IS NOT NULL THEN
   SELECT * INTO al FROM settlement_allocations WHERE id=NEW.allocation_id;
   SELECT * INTO c FROM contributions WHERE id=al.contribution_id;
   IF c.source='treasury' THEN
     IF NEW.distribution_kind<>'treasury_capital_and_result' OR NEW.amount_cents>al.payout_cents THEN RAISE EXCEPTION 'treasury distribution mismatch'; END IF;
   ELSE
     IF NEW.distribution_kind<>'capital_and_result' OR NEW.beneficiary_party_id IS DISTINCT FROM c.party_id OR NEW.amount_cents<>al.payout_cents THEN RAISE EXCEPTION 'participant distribution mismatch'; END IF;
   END IF;
 END IF;
 IF NEW.distribution_kind='manager_share' THEN
   SELECT l.manager_party_id INTO manager FROM settlement_versions v JOIN listings l ON l.id=v.listing_id WHERE v.id=NEW.settlement_version_id;
   IF NEW.beneficiary_party_id IS DISTINCT FROM manager THEN RAISE EXCEPTION 'manager beneficiary mismatch'; END IF;
 END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER guard_distribution BEFORE INSERT ON settlement_distributions FOR EACH ROW EXECUTE FUNCTION settlement_guard_distribution();

-- Diagnostic only: draft proposal may be incomplete. Activation must lock/freeze the exact rows,
-- validate all source records, and assert this plus domain rules in the same transaction as posting.
CREATE VIEW settlement_validation AS
SELECT v.id AS settlement_version_id,
coalesce(a.capital,0) AS allocated_capital_cents,
coalesce(a.result,0) AS allocated_profit_loss_cents,
coalesce(d.total,0) AS distributed_cents,
coalesce(a.capital,0)=v.capital_cents AND coalesce(a.result,0)=v.pool_cents AS allocation_totals_match,
coalesce(d.total,0)=v.escrow_balance_cents AS distribution_total_matches,
coalesce(d.fee,0)=v.fee_cents AND coalesce(d.manager,0)=v.manager_share_cents AND coalesce(d.shareholder,0)=v.shareholder_share_cents AND coalesce(d.reserve,0)=v.reserve_share_cents AS category_totals_match
FROM settlement_versions v
LEFT JOIN LATERAL (SELECT sum(capital_cents) capital,sum(profit_loss_cents) result FROM settlement_allocations WHERE settlement_version_id=v.id) a ON true
LEFT JOIN LATERAL (SELECT sum(amount_cents) total,sum(amount_cents) FILTER(WHERE distribution_kind='service_fee') fee,sum(amount_cents) FILTER(WHERE distribution_kind='manager_share') manager,sum(amount_cents) FILTER(WHERE distribution_kind='shareholder_share') shareholder,sum(amount_cents) FILTER(WHERE distribution_kind='reserve_share') reserve FROM settlement_distributions WHERE settlement_version_id=v.id) d ON true;

COMMIT;
