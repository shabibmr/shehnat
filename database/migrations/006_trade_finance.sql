BEGIN;
SET LOCAL search_path=public,pg_catalog;
CREATE TABLE funding_requests (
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
);

CREATE TABLE contributions (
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
);

CREATE TABLE contribution_refunds (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  contribution_id uuid NOT NULL UNIQUE,
  listing_id uuid NOT NULL REFERENCES listings(id),
  amount_cents bigint NOT NULL CHECK(amount_cents>0),
  ledger_transaction_id uuid NOT NULL UNIQUE REFERENCES ledger_transactions(id),
  reason text NOT NULL CHECK(length(btrim(reason))>0),
  created_by uuid NOT NULL REFERENCES users(id),
  created_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY(contribution_id,listing_id) REFERENCES contributions(id,listing_id)
);

CREATE TABLE shipment_expenses (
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
);

CREATE TABLE expense_payments (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  expense_id uuid NOT NULL REFERENCES shipment_expenses(id),
  amount_cents bigint NOT NULL CHECK(amount_cents>0),
  external_account_id uuid NOT NULL REFERENCES ledger_accounts(id),
  ledger_transaction_id uuid NOT NULL UNIQUE REFERENCES ledger_transactions(id),
  payment_reference text NOT NULL CHECK(length(btrim(payment_reference))>0),
  paid_at timestamptz NOT NULL,
  created_by uuid NOT NULL REFERENCES users(id),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE shipment_sales (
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
);

CREATE TABLE shipment_sale_receipts (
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
);

CREATE TABLE sale_proceeds_utilizations (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  receipt_id uuid NOT NULL REFERENCES shipment_sale_receipts(id),
  target_expense_id uuid NOT NULL REFERENCES shipment_expenses(id),
  amount_cents bigint NOT NULL CHECK(amount_cents>0),
  reason text NOT NULL CHECK(length(btrim(reason))>0),
  requested_by uuid NOT NULL REFERENCES users(id),
  status text NOT NULL DEFAULT 'proposed' CHECK(status IN ('proposed','approved','rejected','consumed','cancelled')),
  approval_request_id uuid REFERENCES approval_requests(id) CHECK(approval_request_id IS NULL),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE shipment_resolutions (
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
);
CREATE INDEX ix_funding_requests_listing ON funding_requests(listing_id,status);
CREATE INDEX ix_contributions_listing ON contributions(listing_id,source);
CREATE INDEX ix_contributions_party ON contributions(party_id,created_at);
CREATE INDEX ix_refunds_listing ON contribution_refunds(listing_id);
CREATE INDEX ix_expenses_shipment ON shipment_expenses(shipment_id,status);
CREATE INDEX ix_expense_payments_expense ON expense_payments(expense_id);
CREATE INDEX ix_sales_shipment ON shipment_sales(shipment_id,status);
CREATE INDEX ix_receipts_sale ON shipment_sale_receipts(sale_id);
CREATE INDEX ix_utilization_receipt ON sale_proceeds_utilizations(receipt_id,status);
CREATE INDEX ix_utilization_expense ON sale_proceeds_utilizations(target_expense_id,status);
CREATE INDEX ix_resolutions_shipment ON shipment_resolutions(shipment_id,status);

-- Keep execution deliberately gated until typed approvals, evidence, domain adapters and runtime tests exist.
CREATE FUNCTION trade_finance_proposal_gate() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF TG_TABLE_NAME='shipment_expenses' THEN
   IF NEW.status NOT IN ('planned','proposed') THEN RAISE EXCEPTION 'expense approval adapter disabled'; END IF;
 ELSE
   IF NEW.status<>'proposed' THEN RAISE EXCEPTION 'trade finance decision adapter disabled'; END IF;
 END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER gate_funding_requests BEFORE INSERT OR UPDATE ON funding_requests FOR EACH ROW EXECUTE FUNCTION trade_finance_proposal_gate();
CREATE TRIGGER gate_shipment_expenses BEFORE INSERT OR UPDATE ON shipment_expenses FOR EACH ROW EXECUTE FUNCTION trade_finance_proposal_gate();
CREATE TRIGGER gate_shipment_sales BEFORE INSERT OR UPDATE ON shipment_sales FOR EACH ROW EXECUTE FUNCTION trade_finance_proposal_gate();
CREATE TRIGGER gate_sale_proceeds_utilizations BEFORE INSERT OR UPDATE ON sale_proceeds_utilizations FOR EACH ROW EXECUTE FUNCTION trade_finance_proposal_gate();
CREATE TRIGGER gate_shipment_resolutions BEFORE INSERT OR UPDATE ON shipment_resolutions FOR EACH ROW EXECUTE FUNCTION trade_finance_proposal_gate();
CREATE FUNCTION trade_finance_execution_gate() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN RAISE EXCEPTION 'trade finance execution adapter disabled: %',TG_TABLE_NAME; END $$;
CREATE TRIGGER gate_contributions BEFORE INSERT ON contributions FOR EACH ROW EXECUTE FUNCTION trade_finance_execution_gate();
CREATE TRIGGER immutable_contributions BEFORE UPDATE OR DELETE ON contributions FOR EACH ROW EXECUTE FUNCTION common_reject_mutation();
CREATE TRIGGER gate_contribution_refunds BEFORE INSERT ON contribution_refunds FOR EACH ROW EXECUTE FUNCTION trade_finance_execution_gate();
CREATE TRIGGER immutable_contribution_refunds BEFORE UPDATE OR DELETE ON contribution_refunds FOR EACH ROW EXECUTE FUNCTION common_reject_mutation();
CREATE TRIGGER gate_expense_payments BEFORE INSERT ON expense_payments FOR EACH ROW EXECUTE FUNCTION trade_finance_execution_gate();
CREATE TRIGGER immutable_expense_payments BEFORE UPDATE OR DELETE ON expense_payments FOR EACH ROW EXECUTE FUNCTION common_reject_mutation();
CREATE TRIGGER gate_shipment_sale_receipts BEFORE INSERT ON shipment_sale_receipts FOR EACH ROW EXECUTE FUNCTION trade_finance_execution_gate();
CREATE TRIGGER immutable_shipment_sale_receipts BEFORE UPDATE OR DELETE ON shipment_sale_receipts FOR EACH ROW EXECUTE FUNCTION common_reject_mutation();

CREATE FUNCTION trade_finance_guard_expense() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF NEW.step_id IS NOT NULL AND NOT EXISTS(SELECT 1 FROM shipment_steps WHERE id=NEW.step_id AND shipment_id=NEW.shipment_id) THEN RAISE EXCEPTION 'expense step belongs to another shipment'; END IF;
 IF TG_OP='UPDATE' AND (OLD.shipment_id<>NEW.shipment_id OR OLD.step_id IS DISTINCT FROM NEW.step_id OR OLD.expense_kind<>NEW.expense_kind) THEN RAISE EXCEPTION 'expense identity immutable'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER guard_expense BEFORE INSERT OR UPDATE ON shipment_expenses FOR EACH ROW EXECUTE FUNCTION trade_finance_guard_expense();

CREATE FUNCTION trade_finance_guard_utilization() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE source_listing uuid; target_listing uuid; source_shipment uuid; target_shipment uuid;
BEGIN
 SELECT v.listing_id,sh.id INTO source_listing,source_shipment FROM shipment_sale_receipts r JOIN shipments sh ON sh.id=r.shipment_id JOIN listing_versions v ON v.id=sh.listing_version_id WHERE r.id=NEW.receipt_id;
 SELECT v.listing_id,sh.id INTO target_listing,target_shipment FROM shipment_expenses e JOIN shipments sh ON sh.id=e.shipment_id JOIN listing_versions v ON v.id=sh.listing_version_id WHERE e.id=NEW.target_expense_id;
 IF source_listing IS NULL OR source_listing IS DISTINCT FROM target_listing OR source_shipment=target_shipment THEN RAISE EXCEPTION 'proceeds must be for another shipment in same listing'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER guard_utilization BEFORE INSERT OR UPDATE ON sale_proceeds_utilizations FOR EACH ROW EXECUTE FUNCTION trade_finance_guard_utilization();

CREATE FUNCTION trade_finance_guard_resolution() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF NEW.resolution_type='resale' AND NOT EXISTS(SELECT 1 FROM shipment_sales WHERE id=NEW.replacement_sale_id AND shipment_id=NEW.shipment_id AND sale_kind='resale') THEN RAISE EXCEPTION 'replacement sale mismatch'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER guard_resolution BEFORE INSERT OR UPDATE ON shipment_resolutions FOR EACH ROW EXECUTE FUNCTION trade_finance_guard_resolution();

-- Reporting views aggregate independently to avoid fan-out double counting.
CREATE VIEW listing_capital_summary AS
SELECT l.id AS listing_id,
coalesce((SELECT sum(c.amount_cents) FROM contributions c WHERE c.listing_id=l.id),0) AS raised_cents,
coalesce((SELECT sum(r.amount_cents) FROM contribution_refunds r WHERE r.listing_id=l.id),0) AS refunded_cents,
coalesce((SELECT sum(c.amount_cents) FROM contributions c WHERE c.listing_id=l.id AND c.source='treasury'),0) AS treasury_raised_cents
FROM listings l;
CREATE VIEW shipment_finance_summary AS
SELECT s.id AS shipment_id,
coalesce((SELECT sum(e.planned_amount_cents) FROM shipment_expenses e WHERE e.shipment_id=s.id AND e.status NOT IN ('rejected','cancelled')),0) AS planned_expense_cents,
coalesce((SELECT sum(p.amount_cents) FROM expense_payments p JOIN shipment_expenses e ON e.id=p.expense_id WHERE e.shipment_id=s.id),0) AS paid_expense_cents,
coalesce((SELECT sum(r.amount_cents) FROM shipment_sale_receipts r WHERE r.shipment_id=s.id),0) AS received_sale_cents
FROM shipments s;
CREATE VIEW listing_trade_finance_summary AS
SELECT v.id AS listing_version_id,v.listing_id,
coalesce(sum(s.paid_expense_cents),0) AS paid_expense_cents,
coalesce(sum(s.received_sale_cents),0) AS received_sale_cents
FROM listing_versions v LEFT JOIN shipments sh ON sh.listing_version_id=v.id LEFT JOIN shipment_finance_summary s ON s.shipment_id=sh.id GROUP BY v.id,v.listing_id;

COMMIT;
