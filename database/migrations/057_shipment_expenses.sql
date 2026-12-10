BEGIN;
SET LOCAL search_path=public,pg_catalog;
INSERT INTO system_settings(key,value,value_type,category,is_editable) VALUES('finance.expense_payments_enabled','false','boolean','finance',false) ON CONFLICT(key) DO NOTHING;
CREATE FUNCTION public.expense_payments_enabled() RETURNS boolean LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$ SELECT coalesce((SELECT value='true'::jsonb FROM public.system_settings WHERE key='finance.expense_payments_enabled'),false) $$;
ALTER TABLE public.shipment_expenses ADD COLUMN approved_by uuid REFERENCES public.users(id), ADD COLUMN decision_reason text, ADD COLUMN evidence_version_id uuid REFERENCES public.document_versions(id), ADD COLUMN request_key text;
CREATE UNIQUE INDEX uq_expense_request_key ON public.shipment_expenses(created_by,request_key) WHERE request_key IS NOT NULL;
CREATE UNIQUE INDEX uq_expense_payment_once ON public.expense_payments(expense_id);
CREATE FUNCTION public.expense_guard_state() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF TG_OP='INSERT' THEN
 IF NEW.status NOT IN ('planned','proposed') OR NEW.approved_by IS NOT NULL THEN RAISE EXCEPTION 'invalid expense initial state'; END IF;
 ELSE
 IF (to_jsonb(NEW)-'status'-'version'-'approved_by'-'decision_reason'-'actual_amount_cents'-'evidence_version_id') IS DISTINCT FROM (to_jsonb(OLD)-'status'-'version'-'approved_by'-'decision_reason'-'actual_amount_cents'-'evidence_version_id') OR NEW.version<>OLD.version+1 THEN RAISE EXCEPTION 'expense identity immutable'; END IF;
 IF NOT ((OLD.status='planned' AND NEW.status='proposed') OR (OLD.status='proposed' AND NEW.status IN ('approved','rejected')) OR (OLD.status='approved' AND NEW.status='closed')) THEN RAISE EXCEPTION 'invalid expense transition'; END IF;
 IF OLD.status<>'planned' AND (NEW.actual_amount_cents IS DISTINCT FROM OLD.actual_amount_cents OR NEW.evidence_version_id IS DISTINCT FROM OLD.evidence_version_id) THEN RAISE EXCEPTION 'expense proposal immutable'; END IF;
 END IF;
 IF NEW.status IN ('approved','closed') AND (NEW.approved_by IS NULL OR NEW.approved_by=NEW.created_by OR NEW.evidence_version_id IS NULL OR NEW.actual_amount_cents IS NULL) THEN RAISE EXCEPTION 'independent expense approval required'; END IF;
 RETURN NEW;
END $$;
DROP TRIGGER gate_shipment_expenses ON public.shipment_expenses;
CREATE TRIGGER gate_shipment_expenses BEFORE INSERT OR UPDATE ON public.shipment_expenses FOR EACH ROW EXECUTE FUNCTION public.expense_guard_state();
CREATE FUNCTION public.expense_context(p_shipment uuid) RETURNS uuid LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE l public.listings%ROWTYPE; v uuid;
BEGIN
 SELECT ls.* INTO l FROM public.shipments sh JOIN public.listing_versions lv ON lv.id=sh.listing_version_id JOIN public.listings ls ON ls.id=lv.listing_id WHERE sh.id=p_shipment FOR UPDATE OF ls;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT listing_version_id INTO v FROM public.shipments WHERE id=p_shipment;
 IF l.status<>'live' OR l.approved_version_id IS DISTINCT FROM v OR NOT EXISTS(SELECT 1 FROM public.shipment_execution_runs WHERE shipment_id=p_shipment) OR EXISTS(SELECT 1 FROM public.listing_cancellations WHERE listing_id=l.id AND status IN ('proposed','approved','executed')) THEN RAISE EXCEPTION 'shipment unavailable'; END IF;
 RETURN l.id;
END $$;
CREATE FUNCTION public.expense_evidence_valid(p_document uuid,p_manager uuid) RETURNS boolean LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$ SELECT EXISTS(SELECT 1 FROM public.document_versions dv JOIN public.documents d ON d.id=dv.document_id WHERE dv.id=p_document AND d.owner_party_id=p_manager AND d.document_type='expense_evidence' AND d.status='active' AND dv.scan_status='clean') $$;
CREATE FUNCTION public.expense_budget_check(p_shipment uuid,p_step uuid,p_kind text,p_amount bigint,p_exclude uuid) RETURNS void LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE budget bigint; committed numeric;
BEGIN
 IF p_kind='goods' THEN SELECT expected_goods_cost_cents INTO budget FROM public.shipments WHERE id=p_shipment;
 ELSIF p_kind='step' THEN SELECT planned_cost_cents INTO budget FROM public.shipment_steps WHERE id=p_step AND shipment_id=p_shipment;
 ELSE RAISE EXCEPTION 'unplanned expense requires overrun approval adapter'; END IF;
 SELECT coalesce(sum(actual_amount_cents),0) INTO committed FROM public.shipment_expenses WHERE shipment_id=p_shipment AND expense_kind=p_kind AND step_id IS NOT DISTINCT FROM p_step AND status IN ('approved','closed') AND id IS DISTINCT FROM p_exclude;
 IF budget IS NULL OR committed+p_amount>budget THEN RAISE EXCEPTION 'overrun approval required'; END IF;
END $$;
CREATE FUNCTION public.expense_propose(p_actor uuid,p_shipment uuid,p_step uuid,p_category uuid,p_kind text,p_description text,p_amount bigint,p_document uuid,p_key text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE lid uuid; manager uuid; r public.shipment_expenses%ROWTYPE; budget bigint;
BEGIN
 IF p_kind IS NULL OR p_kind NOT IN ('goods','step','unplanned') OR (p_kind='step')<>(p_step IS NOT NULL) OR p_amount IS NULL OR p_amount NOT BETWEEN 1 AND 1000000000 OR length(btrim(coalesce(p_description,''))) NOT BETWEEN 1 AND 1000 OR p_key IS NULL OR p_key !~ '^[A-Za-z0-9_.:-]{1,100}$' THEN RAISE EXCEPTION 'invalid expense' USING ERRCODE='22023'; END IF;
 lid:=public.expense_context(p_shipment);
 SELECT manager_party_id INTO manager FROM public.listings WHERE id=lid;
 PERFORM public.shipment_actor(p_actor,manager);
 SELECT * INTO r FROM public.shipment_expenses WHERE created_by=p_actor AND request_key=p_key;
 IF FOUND THEN
 IF r.shipment_id<>p_shipment OR r.step_id IS DISTINCT FROM p_step OR r.category_id IS DISTINCT FROM p_category OR r.expense_kind<>p_kind OR r.description<>btrim(p_description) OR r.actual_amount_cents<>p_amount OR r.evidence_version_id IS DISTINCT FROM p_document THEN RAISE EXCEPTION 'idempotency conflict' USING ERRCODE='40001'; END IF;
 RETURN jsonb_build_object('id',r.id,'status',r.status,'version',r.version,'replayed',true);
 END IF;
 IF NOT public.expense_evidence_valid(p_document,manager) THEN RAISE EXCEPTION 'clean expense evidence required'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.expense_categories WHERE id=p_category AND is_active) THEN RAISE EXCEPTION 'invalid category' USING ERRCODE='22023'; END IF;
 IF p_kind='goods' THEN SELECT expected_goods_cost_cents INTO budget FROM public.shipments WHERE id=p_shipment;
 ELSIF p_kind='step' THEN SELECT planned_cost_cents INTO budget FROM public.shipment_steps WHERE id=p_step AND shipment_id=p_shipment;
 ELSE budget:=0; END IF;
 IF budget IS NULL THEN RAISE EXCEPTION 'invalid step' USING ERRCODE='22023'; END IF;
 INSERT INTO public.shipment_expenses(shipment_id,step_id,category_id,expense_kind,description,planned_amount_cents,actual_amount_cents,status,created_by,evidence_version_id,request_key) VALUES(p_shipment,p_step,p_category,p_kind,btrim(p_description),budget,p_amount,'proposed',p_actor,p_document,p_key) RETURNING * INTO r;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','expense.propose','shipment_expense',r.id);
 RETURN jsonb_build_object('id',r.id,'status',r.status,'version',r.version,'replayed',false);
END $$;
CREATE FUNCTION public.expense_decide(p_actor uuid,p_expense uuid,p_version integer,p_action text,p_reason text,p_reference text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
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
 UPDATE public.shipment_expenses SET status='approved',approved_by=p_actor,decision_reason=btrim(p_reason),version=version+1 WHERE id=r.id RETURNING * INTO r;
 ELSIF p_action='reject' AND r.status='proposed' THEN
 UPDATE public.shipment_expenses SET status='rejected',decision_reason=btrim(p_reason),version=version+1 WHERE id=r.id RETURNING * INTO r;
 ELSIF p_action='pay' AND r.status='approved' THEN
 IF NOT public.expense_payments_enabled() OR NOT public.internal_funding_enabled() THEN RAISE EXCEPTION 'expense payment disabled' USING ERRCODE='55000'; END IF;
 PERFORM public.expense_budget_check(r.shipment_id,r.step_id,r.expense_kind,r.actual_amount_cents,r.id);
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
CREATE FUNCTION public.expense_guard_payment() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF NOT public.expense_payments_enabled() OR NOT public.internal_funding_enabled() OR NOT EXISTS(SELECT 1 FROM public.shipment_expenses e JOIN public.shipments sh ON sh.id=e.shipment_id JOIN public.listing_versions v ON v.id=sh.listing_version_id JOIN public.ledger_transactions t ON t.id=NEW.ledger_transaction_id JOIN public.ledger_accounts a ON a.listing_id=v.listing_id AND a.kind='escrow' WHERE e.id=NEW.expense_id AND e.status='approved' AND e.actual_amount_cents=NEW.amount_cents AND t.status='posted' AND t.kind='shipment_expense_payment' AND t.reference=e.id::text AND t.created_by=NEW.created_by AND (SELECT count(*) FROM public.ledger_entries WHERE transaction_id=t.id)=2 AND EXISTS(SELECT 1 FROM public.ledger_entries WHERE transaction_id=t.id AND account_id=a.id AND amount_cents=-NEW.amount_cents) AND EXISTS(SELECT 1 FROM public.ledger_entries le JOIN public.ledger_accounts ext ON ext.id=le.account_id WHERE le.transaction_id=t.id AND le.account_id=NEW.external_account_id AND ext.kind='external' AND le.amount_cents=NEW.amount_cents)) THEN RAISE EXCEPTION 'invalid expense payment journal'; END IF;
 RETURN NEW;
END $$;
DROP TRIGGER gate_expense_payments ON public.expense_payments;
CREATE TRIGGER gate_expense_payments BEFORE INSERT ON public.expense_payments FOR EACH ROW EXECUTE FUNCTION public.expense_guard_payment();
CREATE FUNCTION public.expense_read(p_actor uuid,p_shipment uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE manager uuid; items jsonb;
BEGIN
 SELECT l.manager_party_id INTO manager FROM public.shipments sh JOIN public.listing_versions v ON v.id=sh.listing_version_id JOIN public.listings l ON l.id=v.listing_id WHERE sh.id=p_shipment AND l.approved_version_id=v.id;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF NOT public.treasury_staff(p_actor) THEN PERFORM public.shipment_actor(p_actor,manager); ELSE PERFORM public.treasury_require_permission(p_actor); END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.created_at DESC,q.id DESC),'[]'::jsonb) INTO items FROM (SELECT e.id,e.expense_kind,e.description,e.status,e.version,e.planned_amount_cents::text,e.actual_amount_cents::text,p.amount_cents::text paid_cents,p.ledger_transaction_id,e.created_at FROM public.shipment_expenses e LEFT JOIN public.expense_payments p ON p.expense_id=e.id WHERE e.shipment_id=p_shipment ORDER BY e.created_at DESC,e.id DESC LIMIT 101) q;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(items)>100 THEN items-100 ELSE items END,'hasMore',jsonb_array_length(items)>100,'executionEnabled',public.expense_payments_enabled() AND public.internal_funding_enabled(),'paidCents',(SELECT paid_expense_cents::text FROM public.shipment_finance_summary WHERE shipment_id=p_shipment));
END $$;
REVOKE ALL ON FUNCTION public.expense_payments_enabled(),public.expense_context(uuid),public.expense_evidence_valid(uuid,uuid),public.expense_budget_check(uuid,uuid,text,bigint,uuid),public.expense_propose(uuid,uuid,uuid,uuid,text,text,bigint,uuid,text),public.expense_decide(uuid,uuid,integer,text,text,text),public.expense_read(uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.expense_propose(uuid,uuid,uuid,uuid,text,text,bigint,uuid,text),public.expense_decide(uuid,uuid,integer,text,text,text),public.expense_read(uuid,uuid) TO shehnat_api_trade;
COMMIT;
