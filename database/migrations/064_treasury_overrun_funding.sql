BEGIN;
SET LOCAL search_path=public,pg_catalog;
INSERT INTO public.system_settings(key,value,value_type,category,is_editable) VALUES('finance.treasury_overrun_enabled','false','boolean','finance',false) ON CONFLICT(key) DO NOTHING;
CREATE FUNCTION public.overrun_funding_enabled() RETURNS boolean LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $gate$
 SELECT coalesce((SELECT value='true'::jsonb FROM public.system_settings WHERE key='finance.treasury_overrun_enabled'),false)
$gate$;
CREATE TABLE public.expense_overrun_requests(
 id uuid PRIMARY KEY DEFAULT uuidv7(),
 listing_id uuid NOT NULL REFERENCES public.listings(id),
 listing_version_id uuid NOT NULL,
 expense_id uuid NOT NULL REFERENCES public.shipment_expenses(id),
 expense_version integer NOT NULL CHECK(expense_version>0),
 amount_cents bigint NOT NULL CHECK(amount_cents>0),
 budget_excess_cents bigint NOT NULL CHECK(budget_excess_cents>=0 AND budget_excess_cents<=amount_cents),
 proceeds_cents bigint NOT NULL CHECK(proceeds_cents>=0 AND proceeds_cents<=amount_cents),
 shortfall_cents bigint NOT NULL CHECK(shortfall_cents>=0 AND shortfall_cents<=amount_cents),
 evidence_version_id uuid NOT NULL REFERENCES public.document_versions(id),
 reason text NOT NULL CHECK(length(btrim(reason)) BETWEEN 1 AND 1000),
 requested_by uuid NOT NULL REFERENCES public.users(id),
 request_key text NOT NULL CHECK(length(request_key) BETWEEN 1 AND 100),
 status text NOT NULL DEFAULT 'proposed' CHECK(status IN ('proposed','approved','rejected','cancelled','executed')),
 version integer NOT NULL DEFAULT 1 CHECK(version>0),
 approved_by uuid REFERENCES public.users(id), approved_at timestamptz,
 executed_by uuid REFERENCES public.users(id), executed_at timestamptz,
 last_actor_id uuid REFERENCES public.users(id), last_action text, decision_reason text,
 created_at timestamptz NOT NULL DEFAULT now(),
 FOREIGN KEY(listing_version_id,listing_id) REFERENCES public.listing_versions(id,listing_id),
 UNIQUE(requested_by,request_key),
 CHECK (approved_by IS NULL OR approved_by<>requested_by),
 CHECK (executed_by IS NULL OR executed_by<>requested_by),
 CHECK (budget_excess_cents>0 OR shortfall_cents>0)
);
CREATE UNIQUE INDEX uq_open_expense_overrun ON public.expense_overrun_requests(expense_id) WHERE status IN ('proposed','approved','executed');
ALTER TABLE public.expense_overrun_requests ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.expense_overrun_requests FROM PUBLIC;
ALTER TABLE public.funding_requests ADD COLUMN overrun_request_id uuid UNIQUE REFERENCES public.expense_overrun_requests(id);
ALTER TABLE public.funding_requests ADD CONSTRAINT funding_overrun_typed CHECK((request_type='overrun_fill')=(overrun_request_id IS NOT NULL)) NOT VALID;
-- Initial capital remains exactly the immutable target; executed overrun contributions
-- are additional settlement capital, never a substitute for the initial deposit.
CREATE FUNCTION public.initial_funded_capital(p_listing uuid) RETURNS numeric LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $initial$
 SELECT coalesce(sum(c.amount_cents-coalesce(r.amount_cents,0)),0) FROM public.contributions c LEFT JOIN public.contribution_refunds r ON r.contribution_id=c.id LEFT JOIN public.funding_requests f ON f.id=c.funding_request_id WHERE c.listing_id=p_listing AND f.request_type IS DISTINCT FROM 'overrun_fill'
$initial$;
CREATE FUNCTION public.overrun_budget_excess(p_expense uuid) RETURNS bigint LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp AS $budget$
DECLARE e public.shipment_expenses%ROWTYPE; budget bigint; committed numeric;
BEGIN
 SELECT * INTO STRICT e FROM public.shipment_expenses WHERE id=p_expense;
 IF e.expense_kind='unplanned' THEN RETURN e.actual_amount_cents; END IF;
 IF e.expense_kind='goods' THEN SELECT expected_goods_cost_cents INTO budget FROM public.shipments WHERE id=e.shipment_id;
 ELSE SELECT planned_cost_cents INTO budget FROM public.shipment_steps WHERE id=e.step_id AND shipment_id=e.shipment_id; END IF;
 IF budget IS NULL THEN RAISE EXCEPTION 'invalid expense budget'; END IF;
 SELECT coalesce(sum(x.actual_amount_cents-coalesce(o.budget_excess_cents,0)),0) INTO committed FROM public.shipment_expenses x LEFT JOIN public.expense_overrun_requests o ON o.expense_id=x.id AND o.status='executed' WHERE x.shipment_id=e.shipment_id AND x.expense_kind=e.expense_kind AND x.step_id IS NOT DISTINCT FROM e.step_id AND x.status IN ('approved','closed') AND x.id<>e.id;
 IF committed>budget THEN RAISE EXCEPTION 'existing expense budget mismatch'; END IF;
 RETURN greatest(committed+e.actual_amount_cents-budget,0)::bigint;
END $budget$;
CREATE OR REPLACE FUNCTION public.expense_budget_check(p_shipment uuid,p_step uuid,p_kind text,p_amount bigint,p_exclude uuid) RETURNS void LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $budget$
DECLARE e public.shipment_expenses%ROWTYPE; excess bigint; authorized bigint;
BEGIN
 SELECT * INTO e FROM public.shipment_expenses WHERE id=p_exclude AND shipment_id=p_shipment AND step_id IS NOT DISTINCT FROM p_step AND expense_kind=p_kind AND actual_amount_cents=p_amount;
 IF NOT FOUND THEN RAISE EXCEPTION 'expense budget identity mismatch'; END IF;
 excess:=public.overrun_budget_excess(e.id);
 SELECT budget_excess_cents INTO authorized FROM public.expense_overrun_requests WHERE expense_id=e.id AND status='executed';
 IF authorized IS NOT NULL AND NOT public.overrun_funding_enabled() THEN RAISE EXCEPTION 'overrun execution disabled' USING ERRCODE='55000'; END IF;
 IF excess>coalesce(authorized,0) THEN
 IF p_kind='unplanned' THEN RAISE EXCEPTION 'unplanned expense requires overrun approval adapter'; END IF;
 RAISE EXCEPTION 'overrun approval required';
 END IF;
END $budget$;
CREATE FUNCTION public.overrun_snapshot(p_expense uuid) RETURNS jsonb LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $snapshot$
DECLARE e public.shipment_expenses%ROWTYPE; lid uuid; l public.listings%ROWTYPE; cap numeric; used numeric; allocated numeric; gap numeric;
BEGIN
 SELECT * INTO e FROM public.shipment_expenses WHERE id=p_expense;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 lid:=public.expense_context(e.shipment_id);
 SELECT * INTO e FROM public.shipment_expenses WHERE id=p_expense FOR UPDATE;
 SELECT * INTO l FROM public.listings WHERE id=lid;
 IF e.status<>'proposed' OR NOT public.expense_evidence_valid(e.evidence_version_id,l.manager_party_id) THEN RAISE EXCEPTION 'proposed evidenced expense required' USING ERRCODE='23514'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.listing_versions v JOIN public.financial_rule_versions f ON f.id=v.financial_rule_version_id WHERE v.id=l.approved_version_id AND f.status='approved' AND f.effective_from<=now() AND (f.effective_to IS NULL OR f.effective_to>now())) THEN RAISE EXCEPTION 'effective financial rule required' USING ERRCODE='23514'; END IF;
 PERFORM public.proceeds_check_cash(lid,0);
 SELECT raised_cents-refunded_cents INTO cap FROM public.listing_capital_summary WHERE listing_id=lid;
 SELECT coalesce(sum(x.actual_amount_cents-a.total),0) INTO used FROM public.shipment_expenses x JOIN public.shipments sh ON sh.id=x.shipment_id CROSS JOIN LATERAL(SELECT coalesce(sum(u.amount_cents),0) total FROM public.sale_proceeds_utilizations u WHERE u.target_expense_id=x.id AND u.status IN ('approved','consumed')) a WHERE sh.listing_version_id=l.approved_version_id AND x.status IN ('approved','closed');
 IF used>cap THEN RAISE EXCEPTION 'existing expense commitment mismatch' USING ERRCODE='23514'; END IF;
 SELECT coalesce(sum(amount_cents),0) INTO allocated FROM public.sale_proceeds_utilizations WHERE target_expense_id=e.id AND status='approved';
 IF allocated>e.actual_amount_cents THEN RAISE EXCEPTION 'proceeds exceed expense'; END IF;
 IF allocated>0 AND NOT public.sale_proceeds_enabled() THEN RAISE EXCEPTION 'proceeds execution disabled' USING ERRCODE='55000'; END IF;
 gap:=greatest(used+e.actual_amount_cents-allocated-cap,0);
 RETURN jsonb_build_object('listingId',lid,'listingVersionId',l.approved_version_id,'expenseId',e.id,'expenseVersion',e.version,'amountCents',e.actual_amount_cents::text,'budgetExcessCents',public.overrun_budget_excess(e.id)::text,'proceedsCents',allocated::text,'shortfallCents',gap::text,'availableCapitalCents',(cap-used)::text);
END $snapshot$;
CREATE OR REPLACE FUNCTION public.proceeds_check_cash(p_listing uuid,p_pending_payment bigint) RETURNS void LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $cash$
DECLARE v uuid; cap numeric; refunds numeric; target numeric; received numeric; paid numeric; actual numeric;
BEGIN
 SELECT l.approved_version_id,lv.funding_target_cents INTO v,target FROM public.listings l JOIN public.listing_versions lv ON lv.id=l.approved_version_id WHERE l.id=p_listing AND l.status='live' FOR UPDATE OF l;
 IF NOT FOUND OR EXISTS(SELECT 1 FROM public.settlements WHERE listing_id=p_listing) THEN RAISE EXCEPTION 'listing unavailable for expense funding' USING ERRCODE='40001'; END IF;
 SELECT raised_cents,refunded_cents INTO cap,refunds FROM public.listing_capital_summary WHERE listing_id=p_listing;
 SELECT received_sale_cents,paid_expense_cents INTO received,paid FROM public.listing_trade_finance_summary WHERE listing_version_id=v;
 SELECT b.balance_cents INTO actual FROM public.ledger_accounts a JOIN public.ledger_balances b ON b.account_id=a.id WHERE a.listing_id=p_listing AND a.kind='escrow';
 IF public.initial_funded_capital(p_listing) IS DISTINCT FROM target OR refunds<>0 OR actual IS DISTINCT FROM cap-refunds+received-paid-p_pending_payment THEN RAISE EXCEPTION 'expense funding or escrow reconciliation mismatch' USING ERRCODE='23514'; END IF;
END $cash$;

CREATE OR REPLACE FUNCTION public.guard_treasury_request() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF NEW.request_type='overrun_fill' THEN
  IF TG_OP='INSERT' THEN
   IF NEW.status<>'proposed' OR NEW.approval_request_id IS NOT NULL OR NOT EXISTS(SELECT 1 FROM public.expense_overrun_requests o WHERE o.id=NEW.overrun_request_id AND o.status='approved' AND o.listing_id=NEW.listing_id AND o.listing_version_id=NEW.listing_version_id AND o.shortfall_cents=NEW.amount_cents AND o.requested_by=NEW.requested_by) THEN RAISE EXCEPTION 'approved typed overrun required'; END IF;
  ELSE
   IF (to_jsonb(NEW)-'status') IS DISTINCT FROM (to_jsonb(OLD)-'status') OR NOT ((OLD.status='proposed' AND NEW.status='approved' AND EXISTS(SELECT 1 FROM public.expense_overrun_requests o WHERE o.id=NEW.overrun_request_id AND o.status='approved')) OR (OLD.status='approved' AND NEW.status='executed' AND EXISTS(SELECT 1 FROM public.contributions c WHERE c.funding_request_id=NEW.id AND c.source='treasury' AND c.amount_cents=NEW.amount_cents))) THEN RAISE EXCEPTION 'invalid overrun funding transition'; END IF;
  END IF;
  IF NOT public.overrun_funding_enabled() OR NOT public.internal_funding_enabled() OR NOT public.treasury_funding_enabled() THEN RAISE EXCEPTION 'overrun execution disabled' USING ERRCODE='55000'; END IF;
  RETURN NEW;
 END IF;
 IF TG_OP='UPDATE' AND OLD.request_type='overdue_fill' AND OLD.status='approved' AND NEW.status='cancelled' AND (to_jsonb(NEW)-'status') IS NOT DISTINCT FROM (to_jsonb(OLD)-'status') AND NOT EXISTS(SELECT 1 FROM public.contributions WHERE funding_request_id=OLD.id) THEN RETURN NEW; END IF;
 IF TG_OP='INSERT' THEN
 IF NEW.status<>'proposed' OR NEW.approval_request_id IS NOT NULL THEN RAISE EXCEPTION 'invalid initial funding request'; END IF;
 IF NEW.request_type='overdue_fill' THEN
 IF NOT treasury_staff(NEW.requested_by) THEN RAISE EXCEPTION 'finance staff required'; END IF;
 PERFORM treasury_validate_overdue(NEW.listing_id,NEW.listing_version_id,NEW.amount_cents);
 END IF;
 RETURN NEW;
 END IF;
 IF (to_jsonb(NEW)-'status'-'approval_request_id') IS DISTINCT FROM (to_jsonb(OLD)-'status'-'approval_request_id') THEN RAISE EXCEPTION 'funding request immutable'; END IF;
 IF OLD.request_type<>'overdue_fill' THEN RAISE EXCEPTION 'other treasury flows disabled'; END IF;
 IF OLD.approval_request_id IS NOT NULL AND NEW.approval_request_id IS DISTINCT FROM OLD.approval_request_id THEN RAISE EXCEPTION 'approval link immutable'; END IF;
 IF NEW.approval_request_id IS NULL OR NOT EXISTS(SELECT 1 FROM public.approval_requests r JOIN public.approval_subjects s ON s.id=r.subject_id WHERE r.id=NEW.approval_request_id AND s.funding_request_id=NEW.id AND r.subject_type='treasury_funding') THEN RAISE EXCEPTION 'typed approval link required'; END IF;
 IF OLD.status='proposed' AND NEW.status='proposed' AND OLD.approval_request_id IS NULL THEN RETURN NEW; END IF;
 IF OLD.status='proposed' AND NEW.status='approved' AND EXISTS(SELECT 1 FROM public.approval_requests WHERE id=NEW.approval_request_id AND status='approved') THEN RETURN NEW; END IF;
 IF OLD.status='proposed' AND NEW.status='rejected' AND EXISTS(SELECT 1 FROM public.approval_requests WHERE id=NEW.approval_request_id AND status IN ('rejected','returned','cancelled')) THEN RETURN NEW; END IF;
 IF OLD.status='approved' AND NEW.status='executed' AND EXISTS(SELECT 1 FROM public.contributions WHERE funding_request_id=NEW.id AND source='treasury' AND amount_cents=NEW.amount_cents) THEN RETURN NEW; END IF;
 RAISE EXCEPTION 'invalid treasury state transition';
END $$;

CREATE FUNCTION public.overrun_validate_contribution(p_funding uuid,p_listing uuid,p_version uuid,p_amount bigint,p_actor uuid) RETURNS void LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $validate$
DECLARE o public.expense_overrun_requests%ROWTYPE;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF NOT public.overrun_funding_enabled() OR NOT public.internal_funding_enabled() OR NOT public.treasury_funding_enabled() THEN RAISE EXCEPTION 'overrun execution disabled' USING ERRCODE='55000'; END IF;
 SELECT x.* INTO o FROM public.funding_requests f JOIN public.expense_overrun_requests x ON x.id=f.overrun_request_id WHERE f.id=p_funding AND f.request_type='overrun_fill' AND f.status='approved' AND f.listing_id=p_listing AND f.listing_version_id=p_version AND f.amount_cents=p_amount AND x.listing_id=p_listing AND x.listing_version_id=p_version AND x.shortfall_cents=p_amount AND x.status='approved';
 IF NOT FOUND OR o.requested_by=p_actor OR NOT EXISTS(SELECT 1 FROM public.shipment_expenses e WHERE e.id=o.expense_id AND e.created_by<>p_actor AND e.status='proposed' AND e.version=o.expense_version) THEN RAISE EXCEPTION 'independent approved overrun required' USING ERRCODE='42501'; END IF;
END $validate$;
CREATE OR REPLACE FUNCTION guard_internal_contribution() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE l public.listings%ROWTYPE; v public.listing_versions%ROWTYPE; w uuid; esc uuid; raised numeric; remaining numeric; due numeric;
BEGIN
 IF NOT public.internal_funding_enabled() THEN RAISE EXCEPTION 'internal funding disabled'; END IF;
 IF NEW.source='treasury' THEN
 IF NOT treasury_funding_enabled() THEN RAISE EXCEPTION 'treasury execution disabled'; END IF;
 IF EXISTS(SELECT 1 FROM public.funding_requests f WHERE f.id=NEW.funding_request_id AND f.request_type='overrun_fill') THEN
  PERFORM public.overrun_validate_contribution(NEW.funding_request_id,NEW.listing_id,NEW.listing_version_id,NEW.amount_cents,NEW.created_by);
 ELSE
 IF NOT EXISTS(SELECT 1 FROM public.funding_requests f JOIN public.approval_requests r ON r.id=f.approval_request_id WHERE f.id=NEW.funding_request_id AND f.listing_id=NEW.listing_id AND f.listing_version_id=NEW.listing_version_id AND f.amount_cents=NEW.amount_cents AND f.status='approved' AND f.request_type='overdue_fill' AND r.status='approved') OR NOT treasury_staff(NEW.created_by) THEN RAISE EXCEPTION 'approved treasury request required'; END IF;
 PERFORM treasury_validate_overdue(NEW.listing_id,NEW.listing_version_id,NEW.amount_cents);
 END IF;
 SELECT id INTO w FROM public.ledger_accounts WHERE kind='treasury';
 SELECT id INTO esc FROM public.ledger_accounts WHERE kind='escrow' AND listing_id=NEW.listing_id;
 IF w IS NULL OR esc IS NULL OR w IS DISTINCT FROM NEW.source_account_id OR NOT EXISTS(SELECT 1 FROM public.ledger_transactions t WHERE t.id=NEW.ledger_transaction_id AND t.status='posted' AND t.kind='listing_treasury_funding' AND t.reference=NEW.funding_request_id::text AND t.created_by=NEW.created_by AND t.reverses_transaction_id IS NULL) OR (SELECT count(*) FROM public.ledger_entries WHERE transaction_id=NEW.ledger_transaction_id)<>2 OR NOT EXISTS(SELECT 1 FROM public.ledger_entries WHERE transaction_id=NEW.ledger_transaction_id AND account_id=w AND amount_cents=-NEW.amount_cents) OR NOT EXISTS(SELECT 1 FROM public.ledger_entries WHERE transaction_id=NEW.ledger_transaction_id AND account_id=esc AND amount_cents=NEW.amount_cents) THEN RAISE EXCEPTION 'treasury journal mismatch'; END IF;
 RETURN NEW;
 END IF;
 IF NEW.source NOT IN ('manager','investor') THEN RAISE EXCEPTION 'invalid funding source'; END IF;
 SELECT * INTO l FROM public.listings WHERE id=NEW.listing_id FOR UPDATE;
 SELECT * INTO v FROM public.listing_versions WHERE id=l.approved_version_id;
 IF v.id IS DISTINCT FROM NEW.listing_version_id THEN RAISE EXCEPTION 'approved version mismatch'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.financial_rule_versions WHERE id=v.financial_rule_version_id AND status='approved' AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now())) THEN RAISE EXCEPTION 'effective financial rules required'; END IF;
 SELECT id INTO w FROM public.ledger_accounts WHERE kind='wallet' AND party_id=NEW.party_id;
 SELECT id INTO esc FROM public.ledger_accounts WHERE kind='escrow' AND listing_id=l.id;
 IF w IS NULL OR esc IS NULL OR w IS DISTINCT FROM NEW.source_account_id THEN RAISE EXCEPTION 'funding account mismatch'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.parties p JOIN public.users u ON u.id=p.user_id JOIN public.party_roles pr ON pr.party_id=p.id AND pr.role_code=NEW.source AND pr.status='active' WHERE p.id=NEW.party_id AND u.id=NEW.created_by AND u.status='active' AND p.status='active' AND p.kyc_status='approved' AND NOT EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('wallet_hold','account_suspension','investment_block','listing_block') AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now()) AND released_at IS NULL) AND NOT EXISTS(SELECT 1 FROM public.country_restrictions cr WHERE cr.country_id=p.residence_country_id AND cr.restriction_type IN ('investment','all') AND cr.effective_from<=now() AND (cr.effective_to IS NULL OR cr.effective_to>now()) AND cr.revoked_at IS NULL)) THEN RAISE EXCEPTION 'funding party not eligible'; END IF;
 IF EXISTS(SELECT 1 FROM public.listing_deposit_waivers WHERE listing_version_id=v.id) OR EXISTS(SELECT 1 FROM public.listing_parties WHERE listing_version_id=v.id AND is_shareholder) THEN RAISE EXCEPTION 'shareholder or waiver funding disabled'; END IF;
 SELECT coalesce(sum(amount_cents),0) INTO raised FROM public.contributions WHERE listing_id=l.id;
 remaining:=v.funding_target_cents-raised;
 IF NEW.source='manager' THEN
   due:=ceil(v.funding_target_cents::numeric*v.manager_capital_pct/100);
   IF l.status<>'approved' OR l.manager_party_id<>NEW.party_id OR raised<>0 OR NEW.amount_cents<>due THEN RAISE EXCEPTION 'invalid manager deposit'; END IF;
 ELSE
   IF l.status<>'live' OR l.manager_party_id=NEW.party_id OR NEW.amount_cents>remaining OR (NEW.amount_cents<v.minimum_investment_cents AND NEW.amount_cents<>remaining) THEN RAISE EXCEPTION 'invalid investor contribution'; END IF;
 END IF;
 IF NOT EXISTS(SELECT 1 FROM public.ledger_transactions t WHERE t.id=NEW.ledger_transaction_id AND t.status='posted' AND t.kind='listing_'||NEW.source||'_funding' AND t.reference=l.id::text AND t.created_by=NEW.created_by AND t.reverses_transaction_id IS NULL) OR (SELECT count(*) FROM public.ledger_entries WHERE transaction_id=NEW.ledger_transaction_id)<>2 OR NOT EXISTS(SELECT 1 FROM public.ledger_entries WHERE transaction_id=NEW.ledger_transaction_id AND account_id=w AND amount_cents=-NEW.amount_cents) OR NOT EXISTS(SELECT 1 FROM public.ledger_entries WHERE transaction_id=NEW.ledger_transaction_id AND account_id=esc AND amount_cents=NEW.amount_cents) THEN RAISE EXCEPTION 'contribution journal mismatch'; END IF;
 RETURN NEW;
END $$;

CREATE FUNCTION public.overrun_guard() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $guard$
BEGIN
 IF TG_OP='DELETE' THEN RAISE EXCEPTION 'overrun history immutable'; END IF;
 IF TG_OP='INSERT' THEN
 IF NEW.status<>'proposed' OR NEW.version<>1 OR NEW.approved_by IS NOT NULL OR NEW.executed_by IS NOT NULL THEN RAISE EXCEPTION 'invalid overrun request'; END IF;
 ELSE
 IF (to_jsonb(NEW)-'status'-'version'-'approved_by'-'approved_at'-'executed_by'-'executed_at'-'last_actor_id'-'last_action'-'decision_reason') IS DISTINCT FROM (to_jsonb(OLD)-'status'-'version'-'approved_by'-'approved_at'-'executed_by'-'executed_at'-'last_actor_id'-'last_action'-'decision_reason') OR NEW.version<>OLD.version+1 OR NOT ((OLD.status='proposed' AND NEW.status IN ('approved','rejected','cancelled')) OR (OLD.status='approved' AND NEW.status IN ('cancelled','executed'))) THEN RAISE EXCEPTION 'invalid overrun transition'; END IF;
 IF OLD.approved_by IS NOT NULL AND (NEW.approved_by IS DISTINCT FROM OLD.approved_by OR NEW.approved_at IS DISTINCT FROM OLD.approved_at) THEN RAISE EXCEPTION 'overrun approval immutable'; END IF;
 END IF;
 IF NEW.status IN ('approved','executed') AND (NEW.approved_by IS NULL OR NEW.approved_at IS NULL OR NOT public.overrun_funding_enabled()) THEN RAISE EXCEPTION 'approved overrun required'; END IF;
 IF NEW.status='executed' AND (NEW.executed_by IS NULL OR NEW.executed_at IS NULL OR (NEW.shortfall_cents>0 AND NOT EXISTS(SELECT 1 FROM public.funding_requests f JOIN public.contributions c ON c.funding_request_id=f.id WHERE f.overrun_request_id=NEW.id AND f.status='executed' AND c.amount_cents=NEW.shortfall_cents))) THEN RAISE EXCEPTION 'overrun contribution missing'; END IF;
 RETURN NEW;
END $guard$;
CREATE TRIGGER guard_expense_overrun BEFORE INSERT OR UPDATE OR DELETE ON public.expense_overrun_requests FOR EACH ROW EXECUTE FUNCTION public.overrun_guard();
CREATE FUNCTION public.overrun_quote(p_actor uuid,p_expense uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $quote$
DECLARE manager uuid; sh uuid;
BEGIN
 SELECT e.shipment_id,l.manager_party_id INTO sh,manager FROM public.shipment_expenses e JOIN public.shipments s ON s.id=e.shipment_id JOIN public.listing_versions v ON v.id=s.listing_version_id JOIN public.listings l ON l.id=v.listing_id WHERE e.id=p_expense;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF public.treasury_staff(p_actor) THEN PERFORM public.treasury_require_permission(p_actor); ELSE PERFORM public.shipment_actor(p_actor,manager); END IF;
 RETURN public.overrun_snapshot(p_expense)||jsonb_build_object('executionEnabled',public.overrun_funding_enabled() AND public.treasury_funding_enabled() AND public.internal_funding_enabled());
END $quote$;
CREATE FUNCTION public.overrun_propose(p_actor uuid,p_expense uuid,p_version integer,p_reason text,p_doc uuid,p_key text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $propose$
DECLARE e public.shipment_expenses%ROWTYPE; l public.listings%ROWTYPE; o public.expense_overrun_requests%ROWTYPE; q jsonb; lid uuid;
BEGIN
 IF p_version IS NULL OR p_version<1 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 OR p_key IS NULL OR p_key !~ '^[A-Za-z0-9_.:-]{1,100}$' THEN RAISE EXCEPTION 'invalid overrun request' USING ERRCODE='22023'; END IF;
 SELECT * INTO e FROM public.shipment_expenses WHERE id=p_expense;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 lid:=public.expense_context(e.shipment_id);
 SELECT * INTO l FROM public.listings WHERE id=lid;
 IF public.shipment_actor(p_actor,l.manager_party_id)<>'operations' THEN RAISE EXCEPTION 'operations required' USING ERRCODE='42501'; END IF;
 SELECT * INTO o FROM public.expense_overrun_requests WHERE requested_by=p_actor AND request_key=p_key;
 IF FOUND THEN
 IF o.expense_id<>p_expense OR o.expense_version<>p_version OR o.reason<>btrim(p_reason) OR o.evidence_version_id IS DISTINCT FROM p_doc THEN RAISE EXCEPTION 'overrun idempotency conflict' USING ERRCODE='40001'; END IF;
 RETURN jsonb_build_object('id',o.id,'status',o.status,'version',o.version,'shortfallCents',o.shortfall_cents::text,'replayed',true);
 END IF;
 q:=public.overrun_snapshot(e.id);
 IF (q->>'expenseVersion')::integer<>p_version THEN RAISE EXCEPTION 'stale expense' USING ERRCODE='40001'; END IF;
 PERFORM public.sale_evidence_check(e.shipment_id,p_doc,'proceeds_evidence');
 IF (q->>'budgetExcessCents')::bigint=0 AND (q->>'shortfallCents')::bigint=0 THEN RAISE EXCEPTION 'no overrun authorization required' USING ERRCODE='23514'; END IF;
 INSERT INTO public.expense_overrun_requests(listing_id,listing_version_id,expense_id,expense_version,amount_cents,budget_excess_cents,proceeds_cents,shortfall_cents,evidence_version_id,reason,requested_by,request_key) VALUES(lid,l.approved_version_id,e.id,p_version,(q->>'amountCents')::bigint,(q->>'budgetExcessCents')::bigint,(q->>'proceedsCents')::bigint,(q->>'shortfallCents')::bigint,p_doc,btrim(p_reason),p_actor,p_key) RETURNING * INTO o;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','overrun.propose','expense_overrun',o.id,q);
 RETURN jsonb_build_object('id',o.id,'status',o.status,'version',o.version,'shortfallCents',o.shortfall_cents::text,'replayed',false);
END $propose$;
CREATE FUNCTION public.overrun_decide(p_actor uuid,p_id uuid,p_version integer,p_action text,p_reason text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $decision$
DECLARE o public.expense_overrun_requests%ROWTYPE; e public.shipment_expenses%ROWTYPE; lid uuid; q jsonb; w uuid; esc uuid; fid uuid; jid uuid; cid uuid;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_action IS NULL OR p_action NOT IN ('approve','reject','cancel','execute') OR p_version IS NULL OR p_version<1 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid overrun decision' USING ERRCODE='22023'; END IF;
 SELECT * INTO o FROM public.expense_overrun_requests WHERE id=p_id;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO STRICT e FROM public.shipment_expenses WHERE id=o.expense_id;
 lid:=public.expense_context(e.shipment_id);
 SELECT * INTO e FROM public.shipment_expenses WHERE id=o.expense_id FOR UPDATE;
 SELECT * INTO o FROM public.expense_overrun_requests WHERE id=p_id FOR UPDATE;
 IF p_actor IN (o.requested_by,e.created_by) THEN RAISE EXCEPTION 'independent finance required' USING ERRCODE='42501'; END IF;
 IF o.version=p_version+1 AND o.last_actor_id=p_actor AND o.last_action=p_action AND o.decision_reason=btrim(p_reason) THEN
 SELECT c.id,c.ledger_transaction_id INTO cid,jid FROM public.funding_requests f JOIN public.contributions c ON c.funding_request_id=f.id WHERE f.overrun_request_id=o.id;
 RETURN jsonb_build_object('id',o.id,'status',o.status,'version',o.version,'shortfallCents',o.shortfall_cents::text,'contributionId',cid,'journalId',jid,'replayed',true);
 END IF;
 IF o.version<>p_version OR NOT ((o.status='proposed' AND p_action IN ('approve','reject','cancel')) OR (o.status='approved' AND p_action IN ('execute','cancel'))) THEN RAISE EXCEPTION 'stale overrun decision' USING ERRCODE='40001'; END IF;
 IF p_action IN ('approve','execute') THEN
 IF NOT public.overrun_funding_enabled() OR NOT public.internal_funding_enabled() OR NOT public.treasury_funding_enabled() THEN RAISE EXCEPTION 'overrun execution disabled' USING ERRCODE='55000'; END IF;
 q:=public.overrun_snapshot(e.id);
 IF (q->>'listingVersionId')::uuid IS DISTINCT FROM o.listing_version_id OR (q->>'expenseVersion')::integer<>o.expense_version OR (q->>'amountCents')::bigint<>o.amount_cents OR (q->>'budgetExcessCents')::bigint<>o.budget_excess_cents OR (q->>'proceedsCents')::bigint<>o.proceeds_cents OR (q->>'shortfallCents')::bigint<>o.shortfall_cents THEN RAISE EXCEPTION 'overrun snapshot changed; cancel and reapprove' USING ERRCODE='40001'; END IF;
 PERFORM public.sale_evidence_check(e.shipment_id,o.evidence_version_id,'proceeds_evidence');
 END IF;
 IF p_action='approve' THEN
 UPDATE public.expense_overrun_requests SET status='approved',approved_by=p_actor,approved_at=now(),version=version+1,last_actor_id=p_actor,last_action=p_action,decision_reason=btrim(p_reason) WHERE id=o.id RETURNING * INTO o;
 ELSIF p_action='execute' THEN
 IF o.shortfall_cents>0 THEN
 SELECT id INTO w FROM public.ledger_accounts WHERE kind='treasury';
 SELECT id INTO esc FROM public.ledger_accounts WHERE kind='escrow' AND listing_id=lid;
 IF w IS NULL OR esc IS NULL THEN RAISE EXCEPTION 'treasury accounts missing'; END IF;
 INSERT INTO public.funding_requests(listing_id,listing_version_id,request_type,amount_cents,reason,requested_by,overrun_request_id) VALUES(lid,o.listing_version_id,'overrun_fill',o.shortfall_cents,o.reason,o.requested_by,o.id) RETURNING id INTO fid;
 UPDATE public.funding_requests SET status='approved' WHERE id=fid;
 jid:=public.ledger_post('listing_treasury_funding','treasury:'||fid,jsonb_build_array(jsonb_build_object('account_id',w,'amount_cents',(-o.shortfall_cents)::text),jsonb_build_object('account_id',esc,'amount_cents',o.shortfall_cents::text)),fid::text,NULL,p_actor);
 INSERT INTO public.contributions(listing_id,listing_version_id,source,funding_request_id,source_account_id,amount_cents,ledger_transaction_id,created_by) VALUES(lid,o.listing_version_id,'treasury',fid,w,o.shortfall_cents,jid,p_actor) RETURNING id INTO cid;
 UPDATE public.funding_requests SET status='executed' WHERE id=fid;
 END IF;
 UPDATE public.expense_overrun_requests SET status='executed',executed_by=p_actor,executed_at=now(),version=version+1,last_actor_id=p_actor,last_action=p_action,decision_reason=btrim(p_reason) WHERE id=o.id RETURNING * INTO o;
 PERFORM public.proceeds_check_cash(lid,0);
 PERFORM public.proceeds_check_capital(lid,e.id);
 PERFORM public.expense_budget_check(e.shipment_id,e.step_id,e.expense_kind,e.actual_amount_cents,e.id);
 UPDATE public.shipment_expenses SET status='approved',approved_by=o.approved_by,decision_reason=btrim(p_reason),version=version+1 WHERE id=e.id;
 ELSE
 UPDATE public.expense_overrun_requests SET status=CASE p_action WHEN 'reject' THEN 'rejected' ELSE 'cancelled' END,version=version+1,last_actor_id=p_actor,last_action=p_action,decision_reason=btrim(p_reason) WHERE id=o.id RETURNING * INTO o;
 END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','overrun.'||p_action,'expense_overrun',o.id,jsonb_build_object('reason',btrim(p_reason),'contributionId',cid,'journalId',jid));
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,payload) VALUES('overrun.'||p_action,'expense_overrun',o.id,'overrun:'||o.id||':'||o.version,jsonb_build_object('status',o.status,'contributionId',cid));
 RETURN jsonb_build_object('id',o.id,'status',o.status,'version',o.version,'shortfallCents',o.shortfall_cents::text,'contributionId',cid,'journalId',jid,'replayed',false);
END $decision$;
CREATE OR REPLACE FUNCTION public.proceeds_propose(p_actor uuid,p_receipt uuid,p_expense uuid,p_amount bigint,p_reason text,p_doc uuid,p_key text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $propose$
DECLARE lid uuid; manager uuid; e public.shipment_expenses%ROWTYPE; u public.sale_proceeds_utilizations%ROWTYPE;
BEGIN
 IF p_amount IS NULL OR p_amount NOT BETWEEN 1 AND 100000000000 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 OR p_key IS NULL OR p_key !~ '^[A-Za-z0-9_.:-]{1,100}$' THEN RAISE EXCEPTION 'invalid proceeds request' USING ERRCODE='22023'; END IF;
 lid:=public.proceeds_context(p_receipt,p_expense);
 SELECT manager_party_id INTO manager FROM public.listings WHERE id=lid;
 PERFORM public.shipment_actor(p_actor,manager);
 SELECT * INTO u FROM public.sale_proceeds_utilizations WHERE requested_by=p_actor AND request_key=p_key;
 IF FOUND THEN
 IF u.receipt_id<>p_receipt OR u.target_expense_id<>p_expense OR u.amount_cents<>p_amount OR u.reason<>btrim(p_reason) OR u.evidence_version_id IS DISTINCT FROM p_doc THEN RAISE EXCEPTION 'proceeds idempotency conflict' USING ERRCODE='40001'; END IF;
 RETURN jsonb_build_object('id',u.id,'status',u.status,'version',u.version,'replayed',true);
 END IF;
 SELECT * INTO e FROM public.shipment_expenses WHERE id=p_expense FOR UPDATE;
 IF e.status NOT IN ('proposed','approved') OR (e.expense_kind='unplanned' AND NOT public.overrun_funding_enabled()) THEN RAISE EXCEPTION 'expense not eligible for planned proceeds allocation' USING ERRCODE='23514'; END IF;
 IF NOT public.expense_evidence_valid(e.evidence_version_id,manager) THEN RAISE EXCEPTION 'clean expense evidence required' USING ERRCODE='23514'; END IF;
 PERFORM public.sale_evidence_check(e.shipment_id,p_doc,'proceeds_evidence');
 PERFORM public.proceeds_validate_limits(p_receipt,p_expense,p_amount,NULL);
 INSERT INTO public.sale_proceeds_utilizations(receipt_id,target_expense_id,amount_cents,reason,requested_by,evidence_version_id,request_key) VALUES(p_receipt,p_expense,p_amount,btrim(p_reason),p_actor,p_doc,p_key) RETURNING * INTO u;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','proceeds.propose','sale_proceeds_utilization',u.id);
 RETURN jsonb_build_object('id',u.id,'status',u.status,'version',u.version,'replayed',false);
END $propose$;

CREATE OR REPLACE FUNCTION public.proceeds_decide(p_actor uuid,p_id uuid,p_version integer,p_action text,p_reason text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $decision$
DECLARE u public.sale_proceeds_utilizations%ROWTYPE; e public.shipment_expenses%ROWTYPE; lid uuid; manager uuid; escrow numeric; reserved numeric;
BEGIN
 IF p_version IS NULL OR p_version<1 OR p_action IS NULL OR p_action NOT IN ('approve','reject','cancel') OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid proceeds decision' USING ERRCODE='22023'; END IF;
 SELECT * INTO u FROM public.sale_proceeds_utilizations WHERE id=p_id;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 lid:=public.proceeds_context(u.receipt_id,u.target_expense_id);
 SELECT manager_party_id INTO manager FROM public.listings WHERE id=lid;
 SELECT * INTO e FROM public.shipment_expenses WHERE id=u.target_expense_id FOR UPDATE;
 SELECT * INTO u FROM public.sale_proceeds_utilizations WHERE id=p_id FOR UPDATE;
 IF p_action='cancel' AND u.requested_by=p_actor AND (u.status='proposed' OR (u.status='cancelled' AND u.last_action='cancel' AND u.last_actor_id=p_actor AND u.approved_by IS NULL)) THEN PERFORM public.shipment_actor(p_actor,manager);
 ELSE
 PERFORM public.treasury_require_permission(p_actor);
 IF u.requested_by=p_actor THEN RAISE EXCEPTION 'independent proceeds decision required' USING ERRCODE='42501'; END IF;
 END IF;
 IF u.version=p_version+1 AND u.last_actor_id=p_actor AND u.last_action=p_action AND u.decision_reason=btrim(p_reason) THEN RETURN jsonb_build_object('id',u.id,'status',u.status,'version',u.version,'replayed',true); END IF;
 IF u.version<>p_version OR NOT ((u.status='proposed' AND p_action IN ('approve','reject','cancel')) OR (u.status='approved' AND p_action='cancel')) THEN RAISE EXCEPTION 'stale proceeds decision' USING ERRCODE='40001'; END IF;
 IF p_action='approve' THEN
 IF NOT public.sale_proceeds_enabled() OR NOT public.internal_funding_enabled() THEN RAISE EXCEPTION 'proceeds execution disabled' USING ERRCODE='55000'; END IF;
 IF e.status NOT IN ('proposed','approved') OR (e.expense_kind='unplanned' AND NOT public.overrun_funding_enabled()) OR NOT public.expense_evidence_valid(e.evidence_version_id,manager) THEN RAISE EXCEPTION 'expense unavailable' USING ERRCODE='23514'; END IF;
 PERFORM public.sale_evidence_check(e.shipment_id,u.evidence_version_id,'proceeds_evidence');
 IF e.status='approved' OR NOT public.overrun_funding_enabled() THEN PERFORM public.expense_budget_check(e.shipment_id,e.step_id,e.expense_kind,e.actual_amount_cents,e.id); END IF;
 PERFORM public.proceeds_check_cash(lid,0);
 PERFORM public.proceeds_validate_limits(u.receipt_id,u.target_expense_id,u.amount_cents,u.id);
 UPDATE public.sale_proceeds_utilizations SET status='approved',approved_by=p_actor,approved_at=now(),version=version+1,last_actor_id=p_actor,last_action=p_action,decision_reason=btrim(p_reason) WHERE id=u.id RETURNING * INTO u;
 SELECT b.balance_cents INTO escrow FROM public.ledger_accounts a JOIN public.ledger_balances b ON b.account_id=a.id WHERE a.listing_id=lid AND a.kind='escrow';
 SELECT coalesce(sum(x.amount_cents),0) INTO reserved FROM public.sale_proceeds_utilizations x JOIN public.shipment_expenses ex ON ex.id=x.target_expense_id JOIN public.shipments sh ON sh.id=ex.shipment_id JOIN public.listings l ON l.approved_version_id=sh.listing_version_id WHERE l.id=lid AND x.status='approved';
 IF reserved>escrow THEN RAISE EXCEPTION 'insufficient escrow for reserved proceeds' USING ERRCODE='23514'; END IF;
 PERFORM public.proceeds_check_capital(lid,NULL);
 ELSE
 UPDATE public.sale_proceeds_utilizations SET status=CASE WHEN p_action='reject' THEN 'rejected' ELSE 'cancelled' END,version=version+1,last_actor_id=p_actor,last_action=p_action,decision_reason=btrim(p_reason) WHERE id=u.id RETURNING * INTO u;
 IF u.approved_by IS NOT NULL THEN PERFORM public.proceeds_check_capital(lid,NULL); END IF;
 END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','proceeds.'||p_action,'sale_proceeds_utilization',u.id,jsonb_build_object('reason',btrim(p_reason),'version',u.version));
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,payload) VALUES('proceeds.'||p_action,'sale_proceeds_utilization',u.id,'proceeds:'||u.id||':'||u.version,jsonb_build_object('status',u.status));
 RETURN jsonb_build_object('id',u.id,'status',u.status,'version',u.version,'replayed',false);
END $decision$;

CREATE OR REPLACE FUNCTION public.expense_decide(p_actor uuid,p_expense uuid,p_version integer,p_action text,p_reason text,p_reference text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE r public.shipment_expenses%ROWTYPE; lid uuid; sh uuid; manager uuid; esc uuid; ext uuid; j uuid; paid public.expense_payments%ROWTYPE;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_action IS NULL OR p_action NOT IN ('approve','reject','pay') OR p_version IS NULL OR p_version<1 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 OR (p_action='pay' AND length(btrim(coalesce(p_reference,''))) NOT BETWEEN 1 AND 200) THEN RAISE EXCEPTION 'invalid decision' USING ERRCODE='22023'; END IF;
 SELECT shipment_id INTO sh FROM public.shipment_expenses WHERE id=p_expense;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 lid:=public.expense_context(sh);
 SELECT * INTO r FROM public.shipment_expenses WHERE id=p_expense FOR UPDATE;
 IF p_actor=r.created_by THEN RAISE EXCEPTION 'independent finance required' USING ERRCODE='42501'; END IF;
 IF p_action='pay' AND r.status='closed' THEN
 SELECT * INTO paid FROM public.expense_payments WHERE expense_id=r.id;
 IF paid.payment_reference IS DISTINCT FROM btrim(p_reference) THEN RAISE EXCEPTION 'payment replay conflict' USING ERRCODE='40001'; END IF;
 RETURN jsonb_build_object('id',r.id,'status',r.status,'version',r.version,'journalId',paid.ledger_transaction_id,'replayed',true);
 END IF;
 IF r.version<>p_version THEN RAISE EXCEPTION 'stale expense' USING ERRCODE='40001'; END IF;
 SELECT manager_party_id INTO manager FROM public.listings WHERE id=lid;
 IF p_action<>'reject' AND NOT public.expense_evidence_valid(r.evidence_version_id,manager) THEN RAISE EXCEPTION 'clean evidence required'; END IF;
 IF p_action IN ('approve','reject') AND EXISTS(SELECT 1 FROM public.expense_overrun_requests o WHERE o.expense_id=r.id AND o.status IN ('proposed','approved')) THEN RAISE EXCEPTION 'resolve pending overrun request first' USING ERRCODE='40001'; END IF;
 IF p_action='approve' AND r.status='proposed' THEN
 PERFORM public.expense_budget_check(r.shipment_id,r.step_id,r.expense_kind,r.actual_amount_cents,r.id);
 PERFORM public.proceeds_check_cash(lid,0);
 PERFORM public.proceeds_check_capital(lid,r.id);
 UPDATE public.shipment_expenses SET status='approved',approved_by=p_actor,decision_reason=btrim(p_reason),version=version+1 WHERE id=r.id RETURNING * INTO r;
 ELSIF p_action='reject' AND r.status='proposed' THEN
 PERFORM public.proceeds_cancel_unused(r.id,p_actor,'Expense rejected',true);
 UPDATE public.shipment_expenses SET status='rejected',decision_reason=btrim(p_reason),version=version+1 WHERE id=r.id RETURNING * INTO r;
 ELSIF p_action='pay' AND r.status='approved' THEN
 IF NOT public.expense_payments_enabled() OR NOT public.internal_funding_enabled() THEN RAISE EXCEPTION 'expense payment disabled' USING ERRCODE='55000'; END IF;
 PERFORM public.expense_budget_check(r.shipment_id,r.step_id,r.expense_kind,r.actual_amount_cents,r.id);
 PERFORM public.proceeds_before_payment(lid,r.id,0);
 SELECT id INTO esc FROM public.ledger_accounts WHERE listing_id=lid AND kind='escrow';
 SELECT id INTO ext FROM public.ledger_accounts WHERE code='external:clearing' AND kind='external';
 IF esc IS NULL OR ext IS NULL THEN RAISE EXCEPTION 'expense accounts missing'; END IF;
 j:=public.ledger_post('shipment_expense_payment','expense:'||r.id,jsonb_build_array(jsonb_build_object('account_id',esc,'amount_cents',(-r.actual_amount_cents)::text),jsonb_build_object('account_id',ext,'amount_cents',r.actual_amount_cents::text)),r.id::text,btrim(p_reference),p_actor);
 INSERT INTO public.expense_payments(expense_id,amount_cents,external_account_id,ledger_transaction_id,payment_reference,paid_at,created_by) VALUES(r.id,r.actual_amount_cents,ext,j,btrim(p_reference),now(),p_actor);
 UPDATE public.shipment_expenses SET status='closed',version=version+1 WHERE id=r.id RETURNING * INTO r;
 ELSE RAISE EXCEPTION 'invalid expense state' USING ERRCODE='40001'; END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','expense.'||p_action,'shipment_expense',r.id,jsonb_build_object('reason',btrim(p_reason),'journalId',j));
 RETURN jsonb_build_object('id',r.id,'status',r.status,'version',r.version,'journalId',j,'replayed',false);
END $$;


CREATE OR REPLACE FUNCTION public.shipment_execute(p_actor uuid,p_shipment uuid,p_step uuid,p_version integer,p_action text,p_evidence jsonb) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE l public.listings%ROWTYPE; sh public.shipments%ROWTYPE; st public.shipment_steps%ROWTYPE; run public.shipment_execution_runs%ROWTYPE; who text; doc record; stage integer; target numeric;
BEGIN
 IF p_action IS NULL OR p_action NOT IN ('activate','start','complete','verify') OR p_version IS NULL OR p_version<0 OR jsonb_typeof(p_evidence) IS DISTINCT FROM 'array' OR jsonb_array_length(p_evidence)>30 OR (p_action<>'complete' AND jsonb_array_length(p_evidence)>0) THEN RAISE EXCEPTION 'invalid execution command' USING ERRCODE='22023'; END IF;
 SELECT * INTO sh FROM public.shipments WHERE id=p_shipment;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT ls.* INTO l FROM public.listings ls JOIN public.listing_versions v ON v.listing_id=ls.id WHERE v.id=sh.listing_version_id FOR UPDATE OF ls;
 who:=public.shipment_actor(p_actor,l.manager_party_id);
 IF NOT public.shipment_execution_enabled() THEN RAISE EXCEPTION 'shipment execution disabled' USING ERRCODE='55000'; END IF;
 IF l.status<>'live' OR l.approved_version_id IS DISTINCT FROM sh.listing_version_id OR EXISTS(SELECT 1 FROM public.listing_cancellations WHERE listing_id=l.id AND status IN ('proposed','approved','executed')) THEN RAISE EXCEPTION 'listing execution unavailable'; END IF;
 SELECT funding_target_cents INTO target FROM public.listing_versions WHERE id=l.approved_version_id;
 IF public.initial_funded_capital(l.id) IS DISTINCT FROM target THEN RAISE EXCEPTION 'full funding required'; END IF;
 IF p_action='activate' THEN
 IF p_step IS NOT NULL OR p_version<>0 OR who<>'operations' THEN RAISE EXCEPTION 'operations activation required' USING ERRCODE='42501'; END IF;
 -- Reconcile actual cash across all shipments, not merely the initial deposit.
 IF (SELECT b.balance_cents FROM public.ledger_accounts a JOIN public.ledger_balances b ON b.account_id=a.id WHERE a.listing_id=l.id AND a.kind='escrow') IS DISTINCT FROM
 ((SELECT raised_cents-refunded_cents FROM public.listing_capital_summary WHERE listing_id=l.id) + (SELECT coalesce(sum(r.amount_cents),0) FROM public.shipment_sale_receipts r JOIN public.shipments s ON s.id=r.shipment_id WHERE s.listing_version_id=l.approved_version_id)
 - (SELECT coalesce(sum(p.amount_cents),0) FROM public.expense_payments p JOIN public.shipment_expenses e ON e.id=p.expense_id JOIN public.shipments s ON s.id=e.shipment_id WHERE s.listing_version_id=l.approved_version_id))
 THEN RAISE EXCEPTION 'escrow mismatch'; END IF;
 INSERT INTO public.shipment_execution_runs(shipment_id,activated_by) VALUES(sh.id,p_actor) RETURNING * INTO run;
 INSERT INTO public.shipment_stage_history(shipment_id,stage_id) SELECT sh.id,id FROM public.shipment_stages WHERE stage_no=0 ON CONFLICT DO NOTHING;
 ELSE
 SELECT * INTO run FROM public.shipment_execution_runs WHERE shipment_id=sh.id FOR UPDATE;
 IF NOT FOUND OR run.version<>p_version THEN RAISE EXCEPTION 'stale shipment version' USING ERRCODE='40001'; END IF;
 SELECT * INTO st FROM public.shipment_steps WHERE id=p_step AND shipment_id=sh.id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF p_action IN ('start','complete') AND (st.owner_kind<>who OR (st.owner_user_id IS NOT NULL AND st.owner_user_id<>p_actor)) THEN RAISE EXCEPTION 'step owner required' USING ERRCODE='42501'; END IF;
 IF p_action='start' AND st.status='pending' THEN
 IF EXISTS(SELECT 1 FROM public.shipment_steps x WHERE x.shipment_id=sh.id AND x.sequence_no<st.sequence_no AND NOT(x.status='verified' OR (x.status='done' AND NOT x.verification_required))) THEN RAISE EXCEPTION 'prior steps incomplete'; END IF;
 UPDATE public.shipment_steps SET status='in_progress' WHERE id=st.id;
 ELSIF p_action='complete' AND st.status='in_progress' THEN
 FOR doc IN SELECT * FROM jsonb_to_recordset(p_evidence) AS x("documentType" text,"documentVersionId" uuid) LOOP
 IF NOT EXISTS(SELECT 1 FROM public.shipment_step_requirements q JOIN public.document_versions dv ON dv.id=doc."documentVersionId" JOIN public.documents d ON d.id=dv.document_id WHERE q.step_id=st.id AND q.document_type=doc."documentType" AND d.document_type=q.document_type AND d.owner_party_id=l.manager_party_id AND d.status='active' AND dv.scan_status='clean') THEN RAISE EXCEPTION 'invalid shipment evidence'; END IF;
 INSERT INTO public.shipment_execution_evidence(step_id,document_type,document_version_id,linked_by) VALUES(st.id,doc."documentType",doc."documentVersionId",p_actor);
 END LOOP;
 IF EXISTS(SELECT 1 FROM public.shipment_step_requirements q WHERE q.step_id=st.id AND q.required AND NOT EXISTS(SELECT 1 FROM public.shipment_execution_evidence e WHERE e.step_id=st.id AND e.document_type=q.document_type)) THEN RAISE EXCEPTION 'mandatory evidence missing'; END IF;
 UPDATE public.shipment_steps SET status='done',completed_by=p_actor,completed_at=now() WHERE id=st.id;
 ELSIF p_action='verify' AND st.status='done' AND st.verification_required THEN
 IF who<>'operations' OR st.completed_by=p_actor THEN RAISE EXCEPTION 'independent verification required' USING ERRCODE='42501'; END IF;
 IF EXISTS(SELECT 1 FROM public.shipment_step_requirements q WHERE q.step_id=st.id AND q.required AND NOT EXISTS(SELECT 1 FROM public.shipment_execution_evidence e JOIN public.document_versions dv ON dv.id=e.document_version_id JOIN public.documents d ON d.id=dv.document_id WHERE e.step_id=st.id AND e.document_type=q.document_type AND d.status='active' AND dv.scan_status='clean')) THEN RAISE EXCEPTION 'mandatory evidence unavailable'; END IF;
 UPDATE public.shipment_steps SET status='verified',verified_by=p_actor,verified_at=now() WHERE id=st.id;
 ELSE RAISE EXCEPTION 'invalid step transition' USING ERRCODE='40001'; END IF;
 UPDATE public.shipment_execution_runs SET version=version+1 WHERE shipment_id=sh.id RETURNING * INTO run;
 END IF;
 SELECT derived_stage INTO stage FROM public.shipment_progress WHERE shipment_id=sh.id;
 INSERT INTO public.shipment_stage_history(shipment_id,stage_id) SELECT sh.id,id FROM public.shipment_stages WHERE stage_no BETWEEN 1 AND stage ON CONFLICT DO NOTHING;
 INSERT INTO public.shipment_execution_history(shipment_id,step_id,actor_id,action,version) VALUES(sh.id,p_step,p_actor,p_action,run.version);
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','shipment.'||p_action,'shipment',sh.id,jsonb_build_object('stepId',p_step,'version',run.version,'stage',stage));
 RETURN jsonb_build_object('shipmentId',sh.id,'version',run.version,'derivedStage',stage);
END $$;
CREATE FUNCTION public.overrun_read(p_actor uuid,p_listing uuid,p_offset integer) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $read$
DECLARE l public.listings%ROWTYPE; items jsonb; initial numeric; total numeric; excess numeric; target numeric; summary jsonb;
BEGIN
 SELECT * INTO l FROM public.listings WHERE id=p_listing AND approved_version_id IS NOT NULL FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF public.treasury_staff(p_actor) THEN PERFORM public.treasury_require_permission(p_actor); ELSE PERFORM public.shipment_actor(p_actor,l.manager_party_id); END IF;
 IF p_offset IS NULL OR p_offset NOT BETWEEN 0 AND 100000 THEN RAISE EXCEPTION 'invalid offset' USING ERRCODE='22023'; END IF;
 initial:=public.initial_funded_capital(l.id);
 SELECT funding_target_cents INTO target FROM public.listing_versions WHERE id=l.approved_version_id;
 SELECT raised_cents-refunded_cents INTO total FROM public.listing_capital_summary WHERE listing_id=l.id;
 SELECT coalesce(sum(c.amount_cents-coalesce(r.amount_cents,0)),0) INTO excess FROM public.contributions c JOIN public.funding_requests f ON f.id=c.funding_request_id AND f.request_type='overrun_fill' LEFT JOIN public.contribution_refunds r ON r.contribution_id=c.id WHERE c.listing_id=l.id;
 SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY x.created_at DESC,x.id DESC),'[]'::jsonb) INTO items FROM
 (SELECT o.id,o.expense_id,o.version,o.status,o.amount_cents::text,o.budget_excess_cents::text,o.proceeds_cents::text,o.shortfall_cents::text,o.reason,o.evidence_version_id,o.created_at,o.decision_reason,c.id contribution_id,c.ledger_transaction_id journal_id FROM public.expense_overrun_requests o LEFT JOIN public.funding_requests f ON f.overrun_request_id=o.id LEFT JOIN public.contributions c ON c.funding_request_id=f.id WHERE o.listing_id=p_listing ORDER BY o.created_at DESC,o.id DESC OFFSET p_offset LIMIT 101) x;
 summary:=public.proceeds_read(p_actor,p_listing,0);
 RETURN jsonb_build_object('listingId',p_listing,'originalTargetCents',target::text,'initialCapitalCents',initial::text,'overrunCapitalCents',excess::text,'totalNetCapitalCents',total::text,'reconciliationStatus',CASE WHEN total=initial+excess AND summary->>'reconciliationStatus'='matched' THEN 'matched' ELSE 'mismatch' END,'expectedEscrowCents',summary->>'expectedEscrowCents','actualEscrowCents',summary->>'actualEscrowCents','items',CASE WHEN jsonb_array_length(items)>100 THEN items-100 ELSE items END,'hasMore',jsonb_array_length(items)>100,'executionEnabled',public.overrun_funding_enabled() AND public.treasury_funding_enabled() AND public.internal_funding_enabled());
END $read$;
REVOKE ALL ON FUNCTION public.overrun_funding_enabled(),public.initial_funded_capital(uuid),public.overrun_budget_excess(uuid),public.overrun_snapshot(uuid),public.overrun_validate_contribution(uuid,uuid,uuid,bigint,uuid),public.overrun_guard(),public.overrun_quote(uuid,uuid),public.overrun_propose(uuid,uuid,integer,text,uuid,text),public.overrun_decide(uuid,uuid,integer,text,text),public.overrun_read(uuid,uuid,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.overrun_quote(uuid,uuid),public.overrun_propose(uuid,uuid,integer,text,uuid,text),public.overrun_decide(uuid,uuid,integer,text,text),public.overrun_read(uuid,uuid,integer) TO shehnat_api_trade;
COMMIT;
