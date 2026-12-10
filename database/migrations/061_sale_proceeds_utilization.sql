BEGIN;
SET LOCAL search_path=public,pg_catalog;
-- BE-18: receipt-level reservations; no new ledger credit. All live gates remain closed.
INSERT INTO public.system_settings(key,value,value_type,category,is_editable)
VALUES('finance.sale_proceeds_enabled','false','boolean','finance',false) ON CONFLICT(key) DO NOTHING;
CREATE FUNCTION public.sale_proceeds_enabled() RETURNS boolean LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $gate$
 SELECT coalesce((SELECT value='true'::jsonb FROM public.system_settings WHERE key='finance.sale_proceeds_enabled'),false)
$gate$;
ALTER TABLE public.sale_proceeds_utilizations
 ADD COLUMN version integer NOT NULL DEFAULT 1 CHECK(version>0),
 ADD COLUMN request_key text,
 ADD COLUMN evidence_version_id uuid REFERENCES public.document_versions(id),
 ADD COLUMN approved_by uuid REFERENCES public.users(id),
 ADD COLUMN approved_at timestamptz,
 ADD COLUMN last_actor_id uuid REFERENCES public.users(id),
 ADD COLUMN last_action text,
 ADD COLUMN decision_reason text,
 ADD COLUMN expense_payment_id uuid REFERENCES public.expense_payments(id),
 ADD COLUMN consumed_at timestamptz;
CREATE UNIQUE INDEX uq_proceeds_request_key ON public.sale_proceeds_utilizations(requested_by,request_key) WHERE request_key IS NOT NULL;
CREATE INDEX ix_proceeds_payment ON public.sale_proceeds_utilizations(expense_payment_id) WHERE expense_payment_id IS NOT NULL;
ALTER TABLE public.sale_proceeds_utilizations ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.sale_proceeds_utilizations FROM PUBLIC;
ALTER TABLE public.shipment_sale_evidence DROP CONSTRAINT shipment_sale_evidence_purpose_check;
ALTER TABLE public.shipment_sale_evidence ADD CONSTRAINT shipment_sale_evidence_purpose_check CHECK(purpose IN ('sale_invoice','sale_receipt','sale_shortfall','proceeds_evidence'));
CREATE OR REPLACE FUNCTION public.sale_evidence_upload(p_actor uuid,p_shipment uuid,p_type text,p_filename text,p_mime text,p_size bigint,p_hash text,p_storage text,p_key text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE manager uuid; did uuid; vid uuid;
BEGIN
 PERFORM public.expense_context(p_shipment);
 manager:=public.sale_actor(p_actor,p_shipment);
 IF p_type IS NULL OR p_type NOT IN ('sale_invoice','sale_receipt','sale_shortfall','proceeds_evidence') OR p_filename IS NULL OR length(p_filename) NOT BETWEEN 1 AND 200 OR p_mime IS NULL OR p_mime NOT IN ('application/pdf','image/jpeg','image/png') OR p_size IS NULL OR p_size NOT BETWEEN 1 AND 5242880 OR p_hash IS NULL OR p_hash !~ '^[0-9a-f]{64}$' OR p_storage IS NULL OR p_storage !~ '^[0-9a-f]{64}$' OR p_key IS NULL OR length(btrim(p_key)) NOT BETWEEN 1 AND 200 THEN RAISE EXCEPTION 'invalid evidence metadata' USING ERRCODE='22023'; END IF;
 INSERT INTO public.documents(owner_party_id,document_type,created_by) VALUES(manager,p_type,p_actor) RETURNING id INTO did;
 INSERT INTO public.document_versions(document_id,revision,original_filename,mime_type,size_bytes,sha256,storage_key,encryption_key_id,scan_status,uploaded_by) VALUES(did,1,p_filename,p_mime,p_size,p_hash,p_storage,p_key,'clean',p_actor) RETURNING id INTO vid;
 INSERT INTO public.shipment_sale_evidence VALUES(vid,p_shipment,p_type,p_actor);
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','sale.evidence_upload','document_version',vid);
 RETURN jsonb_build_object('documentVersionId',vid,'scanStatus','clean');
END $$;

CREATE FUNCTION public.proceeds_context(p_receipt uuid,p_expense uuid) RETURNS uuid LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $ctx$
DECLARE sh uuid; lid uuid; source_sh uuid; source_version uuid; target_version uuid;
BEGIN
 SELECT shipment_id INTO sh FROM public.shipment_expenses WHERE id=p_expense;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 lid:=public.expense_context(sh);
 SELECT listing_version_id INTO target_version FROM public.shipments WHERE id=sh;
 SELECT rr.shipment_id,ss.listing_version_id INTO source_sh,source_version
 FROM public.shipment_sale_receipts rr JOIN public.shipments ss ON ss.id=rr.shipment_id
 JOIN public.shipment_sales s ON s.id=rr.sale_id AND s.status='confirmed'
 JOIN public.external_incoming_payment_claims c ON c.source_kind='shipment_receipt' AND c.source_id=rr.id AND c.journal_id=rr.ledger_transaction_id
 WHERE rr.id=p_receipt FOR SHARE OF rr;
 IF NOT FOUND THEN RAISE EXCEPTION 'verified source receipt required' USING ERRCODE='23514'; END IF;
 IF source_version IS DISTINCT FROM target_version OR source_sh=sh THEN RAISE EXCEPTION 'proceeds must be for another shipment in same listing' USING ERRCODE='23514'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.shipment_execution_runs WHERE shipment_id=source_sh) OR EXISTS(SELECT 1 FROM public.settlements WHERE listing_id=lid) THEN RAISE EXCEPTION 'proceeds unavailable' USING ERRCODE='40001'; END IF;
 RETURN lid;
END $ctx$;
-- Under the common listing lock, reconcile the actual ledger with posted cash only.
CREATE FUNCTION public.proceeds_check_cash(p_listing uuid,p_pending_payment bigint) RETURNS void LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $cash$
DECLARE v uuid; cap numeric; refunds numeric; target numeric; received numeric; paid numeric; actual numeric;
BEGIN
 SELECT l.approved_version_id,lv.funding_target_cents INTO v,target FROM public.listings l JOIN public.listing_versions lv ON lv.id=l.approved_version_id WHERE l.id=p_listing AND l.status='live' FOR UPDATE OF l;
 IF NOT FOUND OR EXISTS(SELECT 1 FROM public.settlements WHERE listing_id=p_listing) THEN RAISE EXCEPTION 'listing unavailable for expense funding' USING ERRCODE='40001'; END IF;
 SELECT raised_cents,refunded_cents INTO cap,refunds FROM public.listing_capital_summary WHERE listing_id=p_listing;
 SELECT received_sale_cents,paid_expense_cents INTO received,paid FROM public.listing_trade_finance_summary WHERE listing_version_id=v;
 SELECT b.balance_cents INTO actual FROM public.ledger_accounts a JOIN public.ledger_balances b ON b.account_id=a.id WHERE a.listing_id=p_listing AND a.kind='escrow';
 IF cap-refunds IS DISTINCT FROM target OR refunds<>0 OR actual IS DISTINCT FROM cap-refunds+received-paid-p_pending_payment THEN RAISE EXCEPTION 'expense funding or escrow reconciliation mismatch' USING ERRCODE='23514'; END IF;
END $cash$;
-- Original capital can fund only the non-allocated portion of approved/paid expenses.
-- Unallocated sale receipts never become an implicit budget or funding source.
CREATE FUNCTION public.proceeds_check_capital(p_listing uuid,p_include_expense uuid) RETURNS void LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $capital$
DECLARE cap numeric; committed numeric; invalid boolean;
BEGIN
 SELECT raised_cents-refunded_cents INTO cap FROM public.listing_capital_summary WHERE listing_id=p_listing;
 SELECT coalesce(sum(e.actual_amount_cents-a.total),0),coalesce(bool_or(a.total>e.actual_amount_cents OR e.actual_amount_cents IS NULL),false)
 INTO committed,invalid FROM public.shipment_expenses e JOIN public.shipments sh ON sh.id=e.shipment_id JOIN public.listings l ON l.approved_version_id=sh.listing_version_id
 CROSS JOIN LATERAL(SELECT coalesce(sum(u.amount_cents),0) total FROM public.sale_proceeds_utilizations u WHERE u.target_expense_id=e.id AND u.status IN ('approved','consumed')) a
 WHERE l.id=p_listing AND (e.status IN ('approved','closed') OR e.id=p_include_expense);
 IF invalid OR committed>cap THEN RAISE EXCEPTION 'expense commitments exceed capital plus explicitly authorized proceeds' USING ERRCODE='23514'; END IF;
END $capital$;
CREATE FUNCTION public.proceeds_validate_limits(p_receipt uuid,p_expense uuid,p_amount bigint,p_exclude uuid) RETURNS void LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $limits$
DECLARE receipt_amount bigint; expense_amount bigint; receipt_used numeric; expense_used numeric;
BEGIN
 SELECT amount_cents INTO receipt_amount FROM public.shipment_sale_receipts WHERE id=p_receipt;
 SELECT actual_amount_cents INTO expense_amount FROM public.shipment_expenses WHERE id=p_expense;
 SELECT coalesce(sum(amount_cents),0) INTO receipt_used FROM public.sale_proceeds_utilizations WHERE receipt_id=p_receipt AND status IN ('approved','consumed') AND id IS DISTINCT FROM p_exclude;
 SELECT coalesce(sum(amount_cents),0) INTO expense_used FROM public.sale_proceeds_utilizations WHERE target_expense_id=p_expense AND status IN ('approved','consumed') AND id IS DISTINCT FROM p_exclude;
 IF receipt_amount IS NULL OR expense_amount IS NULL OR p_amount IS NULL OR p_amount<=0 OR receipt_used+p_amount>receipt_amount OR expense_used+p_amount>expense_amount THEN RAISE EXCEPTION 'proceeds exceed available receipt or target expense' USING ERRCODE='23514'; END IF;
END $limits$;
CREATE FUNCTION public.proceeds_guard_state() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $guard$
BEGIN
 IF TG_OP='DELETE' THEN RAISE EXCEPTION 'proceeds history immutable'; END IF;
 IF TG_OP='INSERT' THEN
 IF NEW.status<>'proposed' OR NEW.version<>1 OR NEW.request_key IS NULL OR NEW.evidence_version_id IS NULL OR NEW.approved_by IS NOT NULL OR NEW.expense_payment_id IS NOT NULL OR NEW.consumed_at IS NOT NULL THEN RAISE EXCEPTION 'invalid initial proceeds request'; END IF;
 ELSE
 IF (to_jsonb(NEW)-'status'-'version'-'approved_by'-'approved_at'-'last_actor_id'-'last_action'-'decision_reason'-'expense_payment_id'-'consumed_at') IS DISTINCT FROM (to_jsonb(OLD)-'status'-'version'-'approved_by'-'approved_at'-'last_actor_id'-'last_action'-'decision_reason'-'expense_payment_id'-'consumed_at') OR NEW.version<>OLD.version+1 OR NOT ((OLD.status='proposed' AND NEW.status IN ('approved','rejected','cancelled')) OR (OLD.status='approved' AND NEW.status IN ('consumed','cancelled'))) THEN RAISE EXCEPTION 'invalid proceeds transition'; END IF;
 IF OLD.approved_by IS NOT NULL AND (NEW.approved_by IS DISTINCT FROM OLD.approved_by OR NEW.approved_at IS DISTINCT FROM OLD.approved_at) THEN RAISE EXCEPTION 'proceeds approval immutable'; END IF;
 IF NEW.last_actor_id IS NULL OR length(btrim(coalesce(NEW.decision_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'proceeds decision audit required'; END IF;
 END IF;
 IF NEW.status IN ('approved','consumed') THEN
 IF NOT public.sale_proceeds_enabled() OR NOT public.internal_funding_enabled() THEN RAISE EXCEPTION 'proceeds execution disabled' USING ERRCODE='55000'; END IF;
 IF NEW.approved_by IS NULL OR NEW.approved_by=NEW.requested_by OR NEW.approved_at IS NULL THEN RAISE EXCEPTION 'independent proceeds approval required'; END IF;
 END IF;
 IF NEW.status='consumed' THEN
 IF NEW.consumed_at IS NULL OR NOT EXISTS(SELECT 1 FROM public.expense_payments p WHERE p.id=NEW.expense_payment_id AND p.expense_id=NEW.target_expense_id AND p.amount_cents>=NEW.amount_cents) THEN RAISE EXCEPTION 'proceeds consumption requires exact target payment'; END IF;
 ELSIF NEW.expense_payment_id IS NOT NULL OR NEW.consumed_at IS NOT NULL THEN RAISE EXCEPTION 'unconsumed proceeds cannot have payment'; END IF;
 RETURN NEW;
END $guard$;
DROP TRIGGER gate_sale_proceeds_utilizations ON public.sale_proceeds_utilizations;
CREATE TRIGGER gate_sale_proceeds_utilizations BEFORE INSERT OR UPDATE OR DELETE ON public.sale_proceeds_utilizations FOR EACH ROW EXECUTE FUNCTION public.proceeds_guard_state();
CREATE FUNCTION public.proceeds_propose(p_actor uuid,p_receipt uuid,p_expense uuid,p_amount bigint,p_reason text,p_doc uuid,p_key text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $propose$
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
 IF e.status NOT IN ('proposed','approved') OR e.expense_kind='unplanned' THEN RAISE EXCEPTION 'expense not eligible for planned proceeds allocation' USING ERRCODE='23514'; END IF;
 IF NOT public.expense_evidence_valid(e.evidence_version_id,manager) THEN RAISE EXCEPTION 'clean expense evidence required' USING ERRCODE='23514'; END IF;
 PERFORM public.sale_evidence_check(e.shipment_id,p_doc,'proceeds_evidence');
 PERFORM public.proceeds_validate_limits(p_receipt,p_expense,p_amount,NULL);
 INSERT INTO public.sale_proceeds_utilizations(receipt_id,target_expense_id,amount_cents,reason,requested_by,evidence_version_id,request_key) VALUES(p_receipt,p_expense,p_amount,btrim(p_reason),p_actor,p_doc,p_key) RETURNING * INTO u;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','proceeds.propose','sale_proceeds_utilization',u.id);
 RETURN jsonb_build_object('id',u.id,'status',u.status,'version',u.version,'replayed',false);
END $propose$;
CREATE FUNCTION public.proceeds_decide(p_actor uuid,p_id uuid,p_version integer,p_action text,p_reason text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $decision$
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
 IF e.status NOT IN ('proposed','approved') OR e.expense_kind='unplanned' OR NOT public.expense_evidence_valid(e.evidence_version_id,manager) THEN RAISE EXCEPTION 'expense unavailable' USING ERRCODE='23514'; END IF;
 PERFORM public.sale_evidence_check(e.shipment_id,u.evidence_version_id,'proceeds_evidence');
 PERFORM public.expense_budget_check(e.shipment_id,e.step_id,e.expense_kind,e.actual_amount_cents,e.id);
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
CREATE FUNCTION public.proceeds_before_payment(p_listing uuid,p_expense uuid,p_pending bigint) RETURNS void LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $before$
DECLARE e public.shipment_expenses%ROWTYPE; u public.sale_proceeds_utilizations%ROWTYPE; manager uuid; other_reserved numeric; actual numeric;
BEGIN
 SELECT * INTO STRICT e FROM public.shipment_expenses WHERE id=p_expense FOR UPDATE;
 IF e.status<>'approved' THEN RAISE EXCEPTION 'approved expense required'; END IF;
 PERFORM public.proceeds_check_cash(p_listing,p_pending);
 PERFORM public.proceeds_check_capital(p_listing,e.id);
 SELECT manager_party_id INTO manager FROM public.listings WHERE id=p_listing;
 FOR u IN SELECT * FROM public.sale_proceeds_utilizations WHERE target_expense_id=e.id AND status='approved' ORDER BY id FOR UPDATE LOOP
 IF NOT public.sale_proceeds_enabled() OR NOT public.internal_funding_enabled() THEN RAISE EXCEPTION 'proceeds execution disabled' USING ERRCODE='55000'; END IF;
 IF public.proceeds_context(u.receipt_id,e.id) IS DISTINCT FROM p_listing OR NOT public.expense_evidence_valid(e.evidence_version_id,manager) THEN RAISE EXCEPTION 'proceeds target unavailable'; END IF;
 PERFORM public.sale_evidence_check(e.shipment_id,u.evidence_version_id,'proceeds_evidence');
 PERFORM public.proceeds_validate_limits(u.receipt_id,e.id,u.amount_cents,u.id);
 END LOOP;
 SELECT b.balance_cents INTO actual FROM public.ledger_accounts a JOIN public.ledger_balances b ON b.account_id=a.id WHERE a.listing_id=p_listing AND a.kind='escrow';
 SELECT coalesce(sum(x.amount_cents),0) INTO other_reserved FROM public.sale_proceeds_utilizations x JOIN public.shipment_expenses ex ON ex.id=x.target_expense_id JOIN public.shipments sh ON sh.id=ex.shipment_id JOIN public.listings l ON l.approved_version_id=sh.listing_version_id WHERE l.id=p_listing AND x.status='approved' AND x.target_expense_id<>e.id;
 IF actual<other_reserved+e.actual_amount_cents-p_pending THEN RAISE EXCEPTION 'expense would spend another reservation' USING ERRCODE='23514'; END IF;
END $before$;
CREATE FUNCTION public.proceeds_cancel_unused(p_expense uuid,p_actor uuid,p_reason text,p_include_approved boolean) RETURNS void LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $cancel$
DECLARE u public.sale_proceeds_utilizations%ROWTYPE;
BEGIN
 FOR u IN UPDATE public.sale_proceeds_utilizations SET status='cancelled',version=version+1,last_actor_id=p_actor,last_action='cancel',decision_reason=p_reason WHERE target_expense_id=p_expense AND (status='proposed' OR (p_include_approved AND status='approved')) RETURNING * LOOP
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','proceeds.cancel','sale_proceeds_utilization',u.id,jsonb_build_object('reason',p_reason,'version',u.version));
 END LOOP;
END $cancel$;
-- Existing ledger guard still validates journal kind, exact accounts and amount.
-- This additional guard is evaluated after ledger_post but before the payment row.
CREATE FUNCTION public.proceeds_guard_expense_payment() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $payment$
DECLARE sh uuid; lid uuid;
BEGIN
 SELECT shipment_id INTO STRICT sh FROM public.shipment_expenses WHERE id=NEW.expense_id;
 lid:=public.expense_context(sh);
 PERFORM public.proceeds_before_payment(lid,NEW.expense_id,NEW.amount_cents);
 RETURN NEW;
END $payment$;
CREATE TRIGGER proceeds_guard_expense_payment BEFORE INSERT ON public.expense_payments FOR EACH ROW EXECUTE FUNCTION public.proceeds_guard_expense_payment();
CREATE FUNCTION public.proceeds_consume_payment() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $consume$
DECLARE u public.sale_proceeds_utilizations%ROWTYPE; total numeric;
BEGIN
 SELECT coalesce(sum(amount_cents),0) INTO total FROM public.sale_proceeds_utilizations WHERE target_expense_id=NEW.expense_id AND status='approved';
 IF total>NEW.amount_cents THEN RAISE EXCEPTION 'allocation consumption exceeds expense payment'; END IF;
 FOR u IN UPDATE public.sale_proceeds_utilizations SET status='consumed',expense_payment_id=NEW.id,consumed_at=now(),version=version+1,last_actor_id=NEW.created_by,last_action='consume',decision_reason='Linked to posted expense payment' WHERE target_expense_id=NEW.expense_id AND status='approved' RETURNING * LOOP
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(NEW.created_by,'user','proceeds.consume','sale_proceeds_utilization',u.id,jsonb_build_object('paymentId',NEW.id,'journalId',NEW.ledger_transaction_id));
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,payload) VALUES('proceeds.consumed','sale_proceeds_utilization',u.id,'proceeds:'||u.id||':'||u.version,jsonb_build_object('paymentId',NEW.id,'amountCents',u.amount_cents::text));
 END LOOP;
 PERFORM public.proceeds_cancel_unused(NEW.expense_id,NEW.created_by,'Expense paid',false);
 RETURN NEW;
END $consume$;
CREATE TRIGGER proceeds_consume_payment AFTER INSERT ON public.expense_payments FOR EACH ROW EXECUTE FUNCTION public.proceeds_consume_payment();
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

CREATE FUNCTION public.proceeds_read(p_actor uuid,p_listing uuid,p_offset integer) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $read$
DECLARE l public.listings%ROWTYPE; items jsonb; receipts jsonb; received numeric; reserved numeric; consumed numeric; capital numeric; paid numeric; expected numeric; actual numeric; inconsistent boolean; committed numeric;
BEGIN
 SELECT * INTO l FROM public.listings WHERE id=p_listing AND approved_version_id IS NOT NULL FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF public.treasury_staff(p_actor) THEN PERFORM public.treasury_require_permission(p_actor); ELSE PERFORM public.shipment_actor(p_actor,l.manager_party_id); END IF;
 IF p_offset IS NULL OR p_offset NOT BETWEEN 0 AND 100000 THEN RAISE EXCEPTION 'invalid offset' USING ERRCODE='22023'; END IF;
 SELECT coalesce(sum(r.amount_cents),0) INTO received FROM public.shipment_sale_receipts r JOIN public.shipments s ON s.id=r.shipment_id WHERE s.listing_version_id=l.approved_version_id;
 SELECT coalesce(sum(u.amount_cents) FILTER(WHERE u.status='approved'),0),coalesce(sum(u.amount_cents) FILTER(WHERE u.status='consumed'),0) INTO reserved,consumed FROM public.sale_proceeds_utilizations u JOIN public.shipment_sale_receipts r ON r.id=u.receipt_id JOIN public.shipments s ON s.id=r.shipment_id WHERE s.listing_version_id=l.approved_version_id;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.created_at DESC,q.id DESC),'[]'::jsonb) INTO items FROM
 (SELECT u.id,u.receipt_id,u.target_expense_id,u.amount_cents::text,u.status,u.version,u.reason,u.decision_reason,u.evidence_version_id,u.expense_payment_id,u.created_at,u.approved_at,u.consumed_at FROM public.sale_proceeds_utilizations u JOIN public.shipment_sale_receipts r ON r.id=u.receipt_id JOIN public.shipments sh ON sh.id=r.shipment_id WHERE sh.listing_version_id=l.approved_version_id ORDER BY u.created_at DESC,u.id DESC OFFSET p_offset LIMIT 101) q;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id),'[]'::jsonb) INTO receipts FROM
 (SELECT r.id,r.shipment_id,r.amount_cents::text,coalesce(sum(u.amount_cents) FILTER(WHERE u.status='approved'),0)::text reserved_cents,coalesce(sum(u.amount_cents) FILTER(WHERE u.status='consumed'),0)::text consumed_cents,(r.amount_cents-coalesce(sum(u.amount_cents) FILTER(WHERE u.status IN ('approved','consumed')),0))::text available_cents FROM public.shipment_sale_receipts r JOIN public.shipments sh ON sh.id=r.shipment_id LEFT JOIN public.sale_proceeds_utilizations u ON u.receipt_id=r.id WHERE sh.listing_version_id=l.approved_version_id GROUP BY r.id ORDER BY r.id OFFSET p_offset LIMIT 101) q;
 SELECT raised_cents-refunded_cents INTO capital FROM public.listing_capital_summary WHERE listing_id=p_listing;
 SELECT paid_expense_cents INTO paid FROM public.listing_trade_finance_summary WHERE listing_version_id=l.approved_version_id;
 SELECT b.balance_cents INTO actual FROM public.ledger_accounts a JOIN public.ledger_balances b ON b.account_id=a.id WHERE a.listing_id=p_listing AND a.kind='escrow';
 expected:=capital+received-paid;
 SELECT coalesce(sum(e.actual_amount_cents-a.total),0) INTO committed FROM public.shipment_expenses e JOIN public.shipments sh ON sh.id=e.shipment_id CROSS JOIN LATERAL(SELECT coalesce(sum(u.amount_cents),0) total FROM public.sale_proceeds_utilizations u WHERE u.target_expense_id=e.id AND u.status IN ('approved','consumed')) a WHERE sh.listing_version_id=l.approved_version_id AND e.status IN ('approved','closed');
 inconsistent:=EXISTS(SELECT 1 FROM public.shipment_sale_receipts r JOIN public.shipments sh ON sh.id=r.shipment_id WHERE sh.listing_version_id=l.approved_version_id AND (SELECT coalesce(sum(u.amount_cents),0) FROM public.sale_proceeds_utilizations u WHERE u.receipt_id=r.id AND u.status IN ('approved','consumed'))>r.amount_cents)
 OR EXISTS(SELECT 1 FROM public.shipment_expenses e JOIN public.shipments sh ON sh.id=e.shipment_id WHERE sh.listing_version_id=l.approved_version_id AND (SELECT coalesce(sum(u.amount_cents),0) FROM public.sale_proceeds_utilizations u WHERE u.target_expense_id=e.id AND u.status IN ('approved','consumed'))>coalesce(e.actual_amount_cents,0))
 OR EXISTS(SELECT 1 FROM public.sale_proceeds_utilizations u JOIN public.shipment_sale_receipts r ON r.id=u.receipt_id JOIN public.shipments src ON src.id=r.shipment_id JOIN public.shipment_expenses e ON e.id=u.target_expense_id JOIN public.shipments dst ON dst.id=e.shipment_id LEFT JOIN public.expense_payments p ON p.id=u.expense_payment_id WHERE src.listing_version_id=l.approved_version_id AND (src.listing_version_id<>dst.listing_version_id OR src.id=dst.id OR (u.status='consumed' AND (p.id IS NULL OR p.expense_id<>e.id OR e.status<>'closed')) OR (u.status='approved' AND e.status NOT IN ('proposed','approved'))));
 RETURN jsonb_build_object('listingId',p_listing,'receivedCents',received::text,'reservedCents',reserved::text,'consumedCents',consumed::text,'availableCents',(received-reserved-consumed)::text,'expectedEscrowCents',expected::text,'actualEscrowCents',actual::text,'capitalCommittedCents',committed::text,'reconciliationStatus',CASE WHEN l.status='completed' THEN 'post_settlement_not_supported' WHEN actual=expected AND NOT inconsistent AND committed<=capital THEN 'matched' ELSE 'mismatch' END,'items',CASE WHEN jsonb_array_length(items)>100 THEN items-100 ELSE items END,'hasMore',jsonb_array_length(items)>100,'receipts',CASE WHEN jsonb_array_length(receipts)>100 THEN receipts-100 ELSE receipts END,'receiptsHasMore',jsonb_array_length(receipts)>100,'executionEnabled',public.sale_proceeds_enabled() AND public.internal_funding_enabled());
END $read$;
REVOKE ALL ON FUNCTION public.sale_proceeds_enabled(),public.proceeds_context(uuid,uuid),public.proceeds_check_cash(uuid,bigint),public.proceeds_check_capital(uuid,uuid),public.proceeds_validate_limits(uuid,uuid,bigint,uuid),public.proceeds_guard_state(),public.proceeds_before_payment(uuid,uuid,bigint),public.proceeds_cancel_unused(uuid,uuid,text,boolean),public.proceeds_guard_expense_payment(),public.proceeds_consume_payment(),public.proceeds_propose(uuid,uuid,uuid,bigint,text,uuid,text),public.proceeds_decide(uuid,uuid,integer,text,text),public.proceeds_read(uuid,uuid,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.proceeds_propose(uuid,uuid,uuid,bigint,text,uuid,text),public.proceeds_decide(uuid,uuid,integer,text,text),public.proceeds_read(uuid,uuid,integer) TO shehnat_api_trade;
COMMIT;
