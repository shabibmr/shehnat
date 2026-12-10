BEGIN;
SET LOCAL search_path=public,pg_catalog;
CREATE TABLE listings (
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
);

CREATE TABLE listing_versions (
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
);

CREATE TABLE listing_parties (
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
);

CREATE TABLE listing_status_history (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  listing_id uuid NOT NULL REFERENCES listings(id),
  previous_status text,
  new_status text NOT NULL,
  actor_id uuid REFERENCES users(id),
  reason text,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE listing_deposit_waivers (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  listing_version_id uuid NOT NULL UNIQUE REFERENCES listing_versions(id),
  buyer_party_id uuid NOT NULL REFERENCES parties(id),
  stand_in_pct numeric(7,4) NOT NULL CHECK(stand_in_pct>0 AND stand_in_pct<=100),
  reason text NOT NULL CHECK(length(btrim(reason))>0),
  requested_by uuid NOT NULL REFERENCES users(id),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE listing_market_assessments (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  listing_version_id uuid NOT NULL REFERENCES listing_versions(id),
  assessed_by uuid NOT NULL REFERENCES users(id),
  market_price_cents bigint CHECK(market_price_cents>0),
  assessment text NOT NULL CHECK(length(btrim(assessment))>0),
  outcome text NOT NULL CHECK(outcome IN ('acceptable','unacceptable','review')),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE shipments (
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
);

CREATE TABLE shipment_items (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  shipment_id uuid NOT NULL REFERENCES shipments(id),
  description text NOT NULL,
  quantity numeric(18,6) NOT NULL CHECK(quantity>0),
  unit text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE shipment_stages (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  stage_no integer NOT NULL UNIQUE CHECK(stage_no BETWEEN 0 AND 6),
  code text NOT NULL UNIQUE,
  name text NOT NULL
);

CREATE TABLE shipment_stage_history (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  shipment_id uuid NOT NULL REFERENCES shipments(id),
  stage_id uuid NOT NULL REFERENCES shipment_stages(id),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(shipment_id,stage_id)
);

CREATE TABLE step_templates (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  code text NOT NULL,
  revision integer NOT NULL CHECK(revision>0),
  name text NOT NULL,
  status text NOT NULL DEFAULT 'draft' CHECK(status IN ('draft','published','retired')),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(code,revision)
);

CREATE TABLE step_template_items (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  template_id uuid NOT NULL REFERENCES step_templates(id),
  sequence_no integer NOT NULL CHECK(sequence_no>0),
  name text NOT NULL,
  planned_duration_days integer NOT NULL CHECK(planned_duration_days>=0),
  stage_id uuid REFERENCES shipment_stages(id),
  verification_required boolean NOT NULL DEFAULT false,
  UNIQUE(template_id,sequence_no)
);

CREATE TABLE shipment_steps (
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
);

CREATE TABLE shipment_step_requirements (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  step_id uuid NOT NULL REFERENCES shipment_steps(id),
  document_type text NOT NULL,
  required boolean NOT NULL DEFAULT true,
  UNIQUE(step_id,document_type)
);

CREATE TABLE shipment_plan_changes (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  shipment_id uuid NOT NULL REFERENCES shipments(id),
  requested_by uuid NOT NULL REFERENCES users(id),
  reason text NOT NULL CHECK(length(btrim(reason))>0),
  before_snapshot jsonb NOT NULL CHECK(jsonb_typeof(before_snapshot)='object'),
  after_snapshot jsonb NOT NULL CHECK(jsonb_typeof(after_snapshot)='object'),
  changes_cost boolean NOT NULL,
  status text NOT NULL DEFAULT 'proposed' CHECK(status='proposed'),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ix_listings_manager ON listings(manager_party_id,status);
CREATE INDEX ix_listings_status ON listings(status,created_at);
CREATE INDEX ix_listing_parties_version ON listing_parties(listing_version_id,role_code);
CREATE UNIQUE INDEX uq_listing_manager ON listing_parties(listing_version_id) WHERE role_code='manager';
CREATE INDEX ix_listing_history ON listing_status_history(listing_id,created_at);
CREATE INDEX ix_market_version ON listing_market_assessments(listing_version_id);
CREATE INDEX ix_shipment_items ON shipment_items(shipment_id);
CREATE INDEX ix_shipment_steps_stage ON shipment_steps(shipment_id,stage_id);
CREATE INDEX ix_plan_changes ON shipment_plan_changes(shipment_id,created_at);
CREATE UNIQUE INDEX uq_step_template_published ON step_templates(code) WHERE status='published';

ALTER TABLE listings ADD CONSTRAINT fk_listing_approved_version FOREIGN KEY(approved_version_id,id) REFERENCES listing_versions(id,listing_id);
-- No listing existed before this migration. Existing draft escrow rows must be reconciled before applying.
ALTER TABLE ledger_accounts ADD COLUMN listing_id uuid REFERENCES listings(id);
ALTER TABLE ledger_accounts ADD CONSTRAINT ck_escrow_listing CHECK ((kind='escrow')=(listing_id IS NOT NULL));
CREATE UNIQUE INDEX uq_listing_escrow ON ledger_accounts(listing_id) WHERE kind='escrow';

-- Explicitly gate publication, execution and funding until typed approvals and trade finance exist.
CREATE FUNCTION trade_guard_listing() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF NEW.status NOT IN ('draft','in_review','rejected','awaiting_terms','withdrawn') OR NEW.approved_version_id IS NOT NULL OR NEW.live_at IS NOT NULL OR NEW.completed_at IS NOT NULL THEN
   RAISE EXCEPTION 'listing approval and live funding adapter not enabled';
 END IF;
 IF TG_OP='UPDATE' THEN
   IF OLD.manager_party_id<>NEW.manager_party_id OR OLD.listing_number<>NEW.listing_number THEN RAISE EXCEPTION 'listing identity immutable'; END IF;
   IF NEW.status<>OLD.status AND NOT (
     (OLD.status='draft' AND NEW.status IN ('in_review','withdrawn')) OR
     (OLD.status='in_review' AND NEW.status='withdrawn') OR
     (OLD.status IN ('rejected','awaiting_terms') AND NEW.status IN ('draft','withdrawn'))
   ) THEN RAISE EXCEPTION 'listing decision adapter not enabled or invalid transition'; END IF;
 END IF;
 IF NEW.status='in_review' AND NOT EXISTS(SELECT 1 FROM listing_versions v WHERE v.listing_id=NEW.id AND v.revision=NEW.current_revision) THEN RAISE EXCEPTION 'listing revision missing'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER guard_listing BEFORE INSERT OR UPDATE ON listings FOR EACH ROW EXECUTE FUNCTION trade_guard_listing();
CREATE FUNCTION trade_log_listing() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF TG_OP='INSERT' THEN
   INSERT INTO listing_status_history(listing_id,new_status,actor_id) VALUES(NEW.id,NEW.status,NEW.created_by);
 ELSIF OLD.status<>NEW.status THEN
   INSERT INTO listing_status_history(listing_id,previous_status,new_status) VALUES(NEW.id,OLD.status,NEW.status);
 END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER log_listing AFTER INSERT OR UPDATE ON listings FOR EACH ROW EXECUTE FUNCTION trade_log_listing();
CREATE TRIGGER immutable_listing_history BEFORE UPDATE OR DELETE ON listing_status_history FOR EACH ROW EXECUTE FUNCTION common_reject_mutation();
CREATE TRIGGER immutable_listing_versions BEFORE UPDATE OR DELETE ON listing_versions FOR EACH ROW EXECUTE FUNCTION common_reject_mutation();
CREATE TRIGGER immutable_stage_history BEFORE UPDATE OR DELETE ON shipment_stage_history FOR EACH ROW EXECUTE FUNCTION common_reject_mutation();
CREATE TRIGGER immutable_market_assessments BEFORE UPDATE OR DELETE ON listing_market_assessments FOR EACH ROW EXECUTE FUNCTION common_reject_mutation();
CREATE TRIGGER immutable_deposit_waivers BEFORE UPDATE OR DELETE ON listing_deposit_waivers FOR EACH ROW EXECUTE FUNCTION common_reject_mutation();
CREATE TRIGGER immutable_plan_changes BEFORE UPDATE OR DELETE ON shipment_plan_changes FOR EACH ROW EXECUTE FUNCTION common_reject_mutation();

CREATE FUNCTION trade_guard_version_children() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE vid uuid; sid uuid; l listings%ROWTYPE; rev integer;
BEGIN
 IF TG_TABLE_NAME IN ('listing_parties','listing_deposit_waivers','listing_market_assessments','shipments') THEN
   IF TG_OP='DELETE' THEN vid:=OLD.listing_version_id; ELSE vid:=NEW.listing_version_id; END IF;
   IF TG_OP='UPDATE' AND OLD.listing_version_id<>NEW.listing_version_id THEN RAISE EXCEPTION 'cannot move version child'; END IF;
 ELSIF TG_TABLE_NAME IN ('shipment_items','shipment_steps') THEN
   IF TG_OP='DELETE' THEN sid:=OLD.shipment_id; ELSE sid:=NEW.shipment_id; END IF;
   IF TG_OP='UPDATE' AND OLD.shipment_id<>NEW.shipment_id THEN RAISE EXCEPTION 'cannot move shipment child'; END IF;
   SELECT listing_version_id INTO vid FROM shipments WHERE id=sid;
 ELSE
   IF TG_OP='DELETE' THEN SELECT sh.listing_version_id INTO vid FROM shipment_steps st JOIN shipments sh ON sh.id=st.shipment_id WHERE st.id=OLD.step_id;
   ELSE SELECT sh.listing_version_id INTO vid FROM shipment_steps st JOIN shipments sh ON sh.id=st.shipment_id WHERE st.id=NEW.step_id; END IF;
   IF TG_OP='UPDATE' AND OLD.step_id<>NEW.step_id THEN RAISE EXCEPTION 'cannot move requirement'; END IF;
 END IF;
 SELECT ls.* INTO l FROM listing_versions v JOIN listings ls ON ls.id=v.listing_id WHERE v.id=vid FOR UPDATE OF ls;
 SELECT revision INTO rev FROM listing_versions WHERE id=vid;
 -- Once submitted, a revision and its children are frozen. Reviewer assessments are appended separately.
 IF TG_TABLE_NAME='listing_market_assessments' THEN
   IF TG_OP<>'INSERT' OR l.status NOT IN ('draft','in_review') OR rev<>l.current_revision THEN RAISE EXCEPTION 'assessment not on current review'; END IF;
 ELSE
   IF l.status IS DISTINCT FROM 'draft' OR rev<>l.current_revision THEN RAISE EXCEPTION 'revision plan frozen; create new revision'; END IF;
 END IF;
 IF TG_OP='DELETE' THEN RETURN OLD; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER guard_listing_parties BEFORE INSERT OR UPDATE OR DELETE ON listing_parties FOR EACH ROW EXECUTE FUNCTION trade_guard_version_children();
CREATE TRIGGER guard_listing_waivers BEFORE INSERT OR UPDATE OR DELETE ON listing_deposit_waivers FOR EACH ROW EXECUTE FUNCTION trade_guard_version_children();
CREATE TRIGGER guard_listing_assessments BEFORE INSERT ON listing_market_assessments FOR EACH ROW EXECUTE FUNCTION trade_guard_version_children();
CREATE TRIGGER guard_shipments BEFORE INSERT OR UPDATE OR DELETE ON shipments FOR EACH ROW EXECUTE FUNCTION trade_guard_version_children();
CREATE TRIGGER guard_shipment_items BEFORE INSERT OR UPDATE OR DELETE ON shipment_items FOR EACH ROW EXECUTE FUNCTION trade_guard_version_children();
CREATE TRIGGER guard_shipment_steps BEFORE INSERT OR UPDATE OR DELETE ON shipment_steps FOR EACH ROW EXECUTE FUNCTION trade_guard_version_children();
CREATE TRIGGER guard_step_requirements BEFORE INSERT OR UPDATE OR DELETE ON shipment_step_requirements FOR EACH ROW EXECUTE FUNCTION trade_guard_version_children();

CREATE FUNCTION trade_guard_step_state() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE n integer;
BEGIN
 IF NEW.status<>'pending' OR NEW.completed_by IS NOT NULL OR NEW.completed_at IS NOT NULL OR NEW.verified_by IS NOT NULL OR NEW.verified_at IS NOT NULL OR NEW.skip_reason IS NOT NULL THEN RAISE EXCEPTION 'shipment execution adapter not enabled'; END IF;
 IF NEW.stage_id IS NOT NULL THEN
   SELECT stage_no INTO n FROM shipment_stages WHERE id=NEW.stage_id;
   IF n NOT BETWEEN 1 AND 5 THEN RAISE EXCEPTION 'steps may tag only execution stages 1–5'; END IF;
 END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER guard_step_state BEFORE INSERT OR UPDATE ON shipment_steps FOR EACH ROW EXECUTE FUNCTION trade_guard_step_state();

-- A stage is reached only if every tagged earlier/current step is complete and all stage tags exist.
CREATE VIEW shipment_progress AS
SELECT sh.id AS shipment_id,sh.listing_version_id,
coalesce((SELECT max(s.stage_no) FROM shipment_stages s
 WHERE s.stage_no BETWEEN 1 AND 5
 AND NOT EXISTS (SELECT 1 FROM shipment_stages required WHERE required.stage_no BETWEEN 1 AND s.stage_no
 AND NOT EXISTS(SELECT 1 FROM shipment_steps st WHERE st.shipment_id=sh.id AND st.stage_id=required.id))
 AND NOT EXISTS (SELECT 1 FROM shipment_steps st JOIN shipment_stages tag ON tag.id=st.stage_id
 WHERE st.shipment_id=sh.id AND tag.stage_no BETWEEN 1 AND s.stage_no
 AND NOT (st.status IN ('verified','skipped') OR (st.status='done' AND NOT st.verification_required)))),0) AS derived_stage
FROM shipments sh;
CREATE VIEW listing_progress AS
SELECT v.id AS listing_version_id, v.listing_id,
coalesce(min(p.derived_stage),0) AS derived_stage
FROM listing_versions v LEFT JOIN shipment_progress p ON p.listing_version_id=v.id GROUP BY v.id,v.listing_id;
CREATE VIEW listing_plan_totals AS
SELECT v.id AS listing_version_id,
coalesce((SELECT sum(sh.expected_goods_cost_cents) FROM shipments sh WHERE sh.listing_version_id=v.id),0)+
coalesce((SELECT sum(st.planned_cost_cents) FROM shipment_steps st JOIN shipments sh ON sh.id=st.shipment_id WHERE sh.listing_version_id=v.id),0) AS calculated_target_cents,
coalesce((SELECT sum(sh.expected_sale_cents) FROM shipments sh WHERE sh.listing_version_id=v.id),0) AS calculated_sale_cents,
coalesce((SELECT max(sh.planned_start_days::bigint+coalesce((SELECT sum(st.planned_duration_days) FROM shipment_steps st WHERE st.shipment_id=sh.id),0)) FROM shipments sh WHERE sh.listing_version_id=v.id),0) AS calculated_cycle_days
FROM listing_versions v;

CREATE FUNCTION trade_validate_submission() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE v listing_versions%ROWTYPE; t record;
BEGIN
 IF NEW.status='in_review' AND (TG_OP='INSERT' OR OLD.status IS DISTINCT FROM NEW.status) THEN
   SELECT * INTO v FROM listing_versions WHERE listing_id=NEW.id AND revision=NEW.current_revision;
   IF NOT FOUND THEN RAISE EXCEPTION 'missing version'; END IF;
   SELECT * INTO t FROM listing_plan_totals WHERE listing_version_id=v.id;
   IF t.calculated_target_cents<>v.funding_target_cents OR t.calculated_sale_cents<>v.expected_sale_cents OR t.calculated_cycle_days<>v.cycle_days THEN RAISE EXCEPTION 'listing terms disagree with shipment plan'; END IF;
   IF NOT EXISTS(SELECT 1 FROM shipments WHERE listing_version_id=v.id) OR EXISTS(SELECT 1 FROM shipments sh CROSS JOIN generate_series(1,5) AS n(stage_no) WHERE sh.listing_version_id=v.id AND NOT EXISTS(SELECT 1 FROM shipment_steps st JOIN shipment_stages s ON s.id=st.stage_id WHERE st.shipment_id=sh.id AND s.stage_no=n.stage_no)) THEN RAISE EXCEPTION 'shipment stage tags incomplete'; END IF;
   IF NOT EXISTS(SELECT 1 FROM listing_parties lp WHERE lp.listing_version_id=v.id AND lp.role_code='manager' AND lp.party_id=NEW.manager_party_id) THEN RAISE EXCEPTION 'manager link mismatch'; END IF;
 END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER validate_trade_submission BEFORE UPDATE ON listings FOR EACH ROW EXECUTE FUNCTION trade_validate_submission();
-- No direct insertion of in_review rows: drafts are created before their versions.
CREATE FUNCTION trade_initial_draft() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN IF NEW.status<>'draft' OR NEW.current_revision<>0 THEN RAISE EXCEPTION 'listing must start as draft'; END IF; RETURN NEW; END $$;
CREATE TRIGGER initial_trade_draft BEFORE INSERT ON listings FOR EACH ROW EXECUTE FUNCTION trade_initial_draft();

CREATE FUNCTION trade_guard_template() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF TG_OP='INSERT' THEN IF NEW.status<>'draft' THEN RAISE EXCEPTION 'template must start draft'; END IF; RETURN NEW; END IF;
 IF TG_OP='DELETE' THEN IF OLD.status<>'draft' THEN RAISE EXCEPTION 'published template immutable'; END IF; RETURN OLD; END IF;
 IF OLD.status='draft' AND NEW.status IN ('draft','published') THEN RETURN NEW; END IF;
 IF OLD.status='published' AND NEW.status='retired' AND (to_jsonb(OLD)-'status')=(to_jsonb(NEW)-'status') THEN RETURN NEW; END IF;
 RAISE EXCEPTION 'published template immutable';
END $$;
CREATE TRIGGER guard_step_template BEFORE INSERT OR UPDATE OR DELETE ON step_templates FOR EACH ROW EXECUTE FUNCTION trade_guard_template();
CREATE FUNCTION trade_guard_template_item() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE tid uuid; st text;
BEGIN
 IF TG_OP='UPDATE' AND OLD.template_id<>NEW.template_id THEN RAISE EXCEPTION 'cannot move template item'; END IF;
 IF TG_OP='DELETE' THEN tid:=OLD.template_id; ELSE tid:=NEW.template_id; END IF;
 SELECT status INTO st FROM step_templates WHERE id=tid FOR UPDATE;
 IF st IS DISTINCT FROM 'draft' THEN RAISE EXCEPTION 'published template immutable'; END IF;
 IF TG_OP='DELETE' THEN RETURN OLD; END IF; RETURN NEW;
END $$;
CREATE TRIGGER guard_step_template_item BEFORE INSERT OR UPDATE OR DELETE ON step_template_items FOR EACH ROW EXECUTE FUNCTION trade_guard_template_item();
CREATE TRIGGER immutable_stage_master BEFORE UPDATE OR DELETE ON shipment_stages FOR EACH ROW EXECUTE FUNCTION common_reject_mutation();

COMMIT;
