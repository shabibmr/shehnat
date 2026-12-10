BEGIN;
SET LOCAL search_path=public,pg_catalog;
-- BE-17 foundation. No live execution enabled by this migration.
INSERT INTO public.system_settings(key,value,value_type,category,is_editable)
VALUES('finance.sale_receipts_enabled','false','boolean','finance',false) ON CONFLICT(key) DO NOTHING;
CREATE FUNCTION public.sale_receipts_enabled() RETURNS boolean LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT coalesce((SELECT value='true'::jsonb FROM public.system_settings WHERE key='finance.sale_receipts_enabled'),false)
$$;
ALTER TABLE public.shipment_sales ADD COLUMN invoice_date date,
 ADD COLUMN evidence_version_id uuid REFERENCES public.document_versions(id),
 ADD COLUMN confirmed_by uuid REFERENCES public.users(id),
 ADD COLUMN confirmed_at timestamptz,
 ADD COLUMN version integer NOT NULL DEFAULT 1 CHECK(version>0),
 ADD COLUMN decision_reason text;
CREATE UNIQUE INDEX uq_shipment_original_sale ON public.shipment_sales(shipment_id) WHERE sale_kind='original';
-- Pending requests deliberately do not share the posted receipt table.
CREATE TABLE public.shipment_receipt_requests(
 id uuid PRIMARY KEY DEFAULT uuidv7(),sale_id uuid NOT NULL REFERENCES public.shipment_sales(id),
 amount_cents bigint NOT NULL CHECK(amount_cents BETWEEN 1 AND 100000000000),
 received_at timestamptz NOT NULL, receiving_account_ref text NOT NULL CHECK(length(btrim(receiving_account_ref)) BETWEEN 1 AND 200),
 external_reference text NOT NULL CHECK(length(btrim(external_reference)) BETWEEN 1 AND 200),
 payer_name text NOT NULL CHECK(length(btrim(payer_name)) BETWEEN 1 AND 200),
 evidence_version_id uuid NOT NULL REFERENCES public.document_versions(id),
 created_by uuid NOT NULL REFERENCES public.users(id),created_at timestamptz NOT NULL DEFAULT now(),
 status text NOT NULL DEFAULT 'pending' CHECK(status IN ('pending','confirmed','rejected','returned')),
 version integer NOT NULL DEFAULT 1 CHECK(version>0),
 decided_by uuid REFERENCES public.users(id),decided_at timestamptz,reason text,
 posted_receipt_id uuid UNIQUE REFERENCES public.shipment_sale_receipts(id),
 CHECK ((status='confirmed')=(posted_receipt_id IS NOT NULL)),
 CHECK (decided_by IS NULL OR decided_by<>created_by)
);
CREATE TABLE public.shipment_sale_shortfalls(
 id uuid PRIMARY KEY DEFAULT uuidv7(),sale_id uuid NOT NULL REFERENCES public.shipment_sales(id),
 amount_cents bigint NOT NULL CHECK(amount_cents>0),receipt_snapshot_cents bigint NOT NULL CHECK(receipt_snapshot_cents>0),
 sale_version integer NOT NULL CHECK(sale_version>0),reason text NOT NULL CHECK(length(btrim(reason)) BETWEEN 1 AND 1000),
 evidence_version_id uuid NOT NULL REFERENCES public.document_versions(id),
 requested_by uuid NOT NULL REFERENCES public.users(id),created_at timestamptz NOT NULL DEFAULT now(),
 status text NOT NULL DEFAULT 'proposed' CHECK(status IN ('proposed','approved','rejected','stale','reopened')),
 decided_by uuid REFERENCES public.users(id),decided_at timestamptz,
 CHECK(decided_by IS NULL OR decided_by<>requested_by)
);
CREATE UNIQUE INDEX uq_sale_active_shortfall ON public.shipment_sale_shortfalls(sale_id) WHERE status IN ('proposed','approved');
CREATE TABLE public.sale_external_payment_registry(
 receiving_account_ref text NOT NULL,external_reference text NOT NULL,
 receipt_id uuid NOT NULL UNIQUE REFERENCES public.shipment_sale_receipts(id),
 PRIMARY KEY(receiving_account_ref,external_reference)
);
CREATE TRIGGER immutable_sale_external_payment_registry BEFORE UPDATE OR DELETE ON public.sale_external_payment_registry FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
ALTER TABLE public.shipment_receipt_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.shipment_sale_shortfalls ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sale_external_payment_registry ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.shipment_receipt_requests,public.shipment_sale_shortfalls,public.sale_external_payment_registry FROM PUBLIC;
-- The original sale/posted receipt guards from migration 006 remain in force
-- until the complete trusted commands and evidence verification are installed.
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
 IF (SELECT coalesce(sum(c.amount_cents-coalesce(r.amount_cents,0)),0) FROM public.contributions c LEFT JOIN public.contribution_refunds r ON r.contribution_id=c.id WHERE c.listing_id=l.id) IS DISTINCT FROM target THEN RAISE EXCEPTION 'full funding required'; END IF;
 IF p_action='activate' THEN
 IF p_step IS NOT NULL OR p_version<>0 OR who<>'operations' THEN RAISE EXCEPTION 'operations activation required' USING ERRCODE='42501'; END IF;
 -- Reconcile actual cash across all shipments, not merely the initial deposit.
 IF (SELECT b.balance_cents FROM public.ledger_accounts a JOIN public.ledger_balances b ON b.account_id=a.id WHERE a.listing_id=l.id AND a.kind='escrow') IS DISTINCT FROM
 (target + (SELECT coalesce(sum(r.amount_cents),0) FROM public.shipment_sale_receipts r JOIN public.shipments s ON s.id=r.shipment_id WHERE s.listing_version_id=l.approved_version_id)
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

REVOKE ALL ON FUNCTION public.sale_receipts_enabled() FROM PUBLIC;

-- Explicit shipment evidence scope: manager ownership alone is insufficient.
CREATE TABLE public.shipment_sale_evidence(
 document_version_id uuid PRIMARY KEY REFERENCES public.document_versions(id),
 shipment_id uuid NOT NULL REFERENCES public.shipments(id),
 purpose text NOT NULL CHECK(purpose IN ('sale_invoice','sale_receipt','sale_shortfall')),
 uploaded_by uuid NOT NULL REFERENCES public.users(id)
);
ALTER TABLE public.shipment_sale_evidence ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.shipment_sale_evidence FROM PUBLIC;
CREATE TRIGGER immutable_sale_evidence BEFORE UPDATE OR DELETE ON public.shipment_sale_evidence FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE FUNCTION public.sale_actor(p_actor uuid,p_shipment uuid) RETURNS uuid LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $
DECLARE manager uuid;
BEGIN
 SELECT l.manager_party_id INTO manager FROM public.shipments s JOIN public.listing_versions v ON v.id=s.listing_version_id JOIN public.listings l ON l.id=v.listing_id WHERE s.id=p_shipment AND l.approved_version_id=v.id;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF public.treasury_staff(p_actor) THEN PERFORM public.treasury_require_permission(p_actor); ELSE PERFORM public.shipment_actor(p_actor,manager); END IF;
 RETURN manager;
END $;
CREATE FUNCTION public.sale_evidence_check(p_shipment uuid,p_doc uuid,p_type text) RETURNS void LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $
BEGIN
 PERFORM dv.id FROM public.shipment_sale_evidence e JOIN public.document_versions dv ON dv.id=e.document_version_id JOIN public.documents d ON d.id=dv.document_id WHERE e.shipment_id=p_shipment AND e.document_version_id=p_doc AND e.purpose=p_type AND d.document_type=p_type AND d.status='active' AND dv.scan_status='clean' FOR SHARE OF d,dv;
 IF NOT FOUND THEN RAISE EXCEPTION 'clean scoped evidence required' USING ERRCODE='23514'; END IF;
END $;
CREATE FUNCTION public.sale_evidence_upload(p_actor uuid,p_shipment uuid,p_type text,p_filename text,p_mime text,p_size bigint,p_hash text,p_storage text,p_key text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $
DECLARE manager uuid; did uuid; vid uuid;
BEGIN
 PERFORM public.expense_context(p_shipment);
 manager:=public.sale_actor(p_actor,p_shipment);
 IF p_type IS NULL OR p_type NOT IN ('sale_invoice','sale_receipt','sale_shortfall') OR p_filename IS NULL OR length(p_filename) NOT BETWEEN 1 AND 200 OR p_mime IS NULL OR p_mime NOT IN ('application/pdf','image/jpeg','image/png') OR p_size IS NULL OR p_size NOT BETWEEN 1 AND 5242880 OR p_hash IS NULL OR p_hash !~ '^[0-9a-f]{64} OR p_storage IS NULL OR p_storage !~ '^[0-9a-f]{64} OR p_key IS NULL OR length(btrim(p_key)) NOT BETWEEN 1 AND 200 THEN RAISE EXCEPTION 'invalid evidence metadata' USING ERRCODE='22023'; END IF;
 INSERT INTO public.documents(owner_party_id,document_type,created_by) VALUES(manager,p_type,p_actor) RETURNING id INTO did;
 INSERT INTO public.document_versions(document_id,revision,original_filename,mime_type,size_bytes,sha256,storage_key,encryption_key_id,scan_status,uploaded_by) VALUES(did,1,p_filename,p_mime,p_size,p_hash,p_storage,p_key,'clean',p_actor) RETURNING id INTO vid;
 INSERT INTO public.shipment_sale_evidence VALUES(vid,p_shipment,p_type,p_actor);
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','sale.evidence_upload','document_version',vid);
 RETURN jsonb_build_object('documentVersionId',vid,'scanStatus','clean');
END $;
-- Keep the existing posted-receipt gate closed in this first implementation slice.
-- Confirming an invoice is nonmonetary. Every invoice belongs to the approved buyer.
CREATE FUNCTION public.sale_guard_state() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $
BEGIN
 IF TG_OP='DELETE' THEN RAISE EXCEPTION 'sale history immutable'; END IF;
 IF TG_OP='INSERT' THEN
 IF NEW.status<>'proposed' OR NEW.confirmed_by IS NOT NULL OR NEW.confirmed_at IS NOT NULL THEN RAISE EXCEPTION 'invalid initial sale'; END IF;
 ELSE
 IF OLD.sale_kind<>'original' OR OLD.status<>'proposed' OR NEW.status NOT IN ('proposed','confirmed') OR NEW.version<>OLD.version+1 OR (to_jsonb(OLD)-'status'-'version'-'confirmed_by'-'confirmed_at'-'decision_reason'-'invoice_reference'-'invoice_date'-'amount_cents'-'evidence_version_id') IS DISTINCT FROM (to_jsonb(NEW)-'status'-'version'-'confirmed_by'-'confirmed_at'-'decision_reason'-'invoice_reference'-'invoice_date'-'amount_cents'-'evidence_version_id') THEN RAISE EXCEPTION 'invalid sale transition'; END IF;
 END IF;
 IF NEW.status='confirmed' AND (NEW.confirmed_by IS NULL OR NEW.confirmed_by=NEW.created_by OR NEW.confirmed_at IS NULL OR NEW.invoice_date IS NULL OR NEW.evidence_version_id IS NULL OR length(btrim(coalesce(NEW.invoice_reference,''))) NOT BETWEEN 1 AND 200) THEN RAISE EXCEPTION 'independent confirmed sale required'; END IF;
 RETURN NEW;
END $;
DROP TRIGGER gate_shipment_sales ON public.shipment_sales;
CREATE TRIGGER gate_shipment_sales BEFORE INSERT OR UPDATE OR DELETE ON public.shipment_sales FOR EACH ROW EXECUTE FUNCTION public.sale_guard_state();
CREATE FUNCTION public.sale_propose(p_actor uuid,p_shipment uuid,p_invoice text,p_date date,p_amount bigint,p_doc uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $
DECLARE manager uuid; buyer public.listing_parties%ROWTYPE; r public.shipment_sales%ROWTYPE;
BEGIN
 PERFORM public.expense_context(p_shipment);
 manager:=public.sale_actor(p_actor,p_shipment);
 PERFORM public.shipment_actor(p_actor,manager);
 IF p_invoice IS NULL OR length(btrim(p_invoice)) NOT BETWEEN 1 AND 200 OR p_date IS NULL OR p_date>current_date OR p_amount IS NULL OR p_amount NOT BETWEEN 1 AND 100000000000 THEN RAISE EXCEPTION 'invalid invoice' USING ERRCODE='22023'; END IF;
 PERFORM public.sale_evidence_check(p_shipment,p_doc,'sale_invoice');
 SELECT lp.* INTO STRICT buyer FROM public.listing_parties lp JOIN public.shipments s ON s.listing_version_id=lp.listing_version_id WHERE s.id=p_shipment AND lp.role_code='buyer';
 IF buyer.country_id IS NULL THEN RAISE EXCEPTION 'approved buyer country required' USING ERRCODE='23514'; END IF;
 SELECT * INTO r FROM public.shipment_sales WHERE shipment_id=p_shipment AND sale_kind='original' FOR UPDATE;
 IF FOUND THEN
 IF r.created_by<>p_actor OR r.invoice_reference IS DISTINCT FROM btrim(p_invoice) OR r.invoice_date IS DISTINCT FROM p_date OR r.amount_cents<>p_amount OR r.evidence_version_id IS DISTINCT FROM p_doc THEN RAISE EXCEPTION 'original sale already exists' USING ERRCODE='40001'; END IF;
 RETURN jsonb_build_object('id',r.id,'status',r.status,'version',r.version,'replayed',true);
 END IF;
 INSERT INTO public.shipment_sales(shipment_id,sale_kind,buyer_party_id,buyer_name,buyer_country_id,invoice_reference,invoice_date,amount_cents,evidence_version_id,created_by) VALUES(p_shipment,'original',buyer.party_id,buyer.counterparty_name,buyer.country_id,btrim(p_invoice),p_date,p_amount,p_doc,p_actor) RETURNING * INTO r;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','sale.propose','shipment_sale',r.id);
 RETURN jsonb_build_object('id',r.id,'status',r.status,'version',r.version,'replayed',false);
EXCEPTION WHEN no_data_found OR too_many_rows THEN RAISE EXCEPTION 'exactly one approved buyer required' USING ERRCODE='23514';
END $;
CREATE FUNCTION public.sale_confirm(p_actor uuid,p_sale uuid,p_version integer,p_reason text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $
DECLARE sh uuid; r public.shipment_sales%ROWTYPE;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 SELECT shipment_id INTO sh FROM public.shipment_sales WHERE id=p_sale;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 PERFORM public.expense_context(sh);
 SELECT * INTO r FROM public.shipment_sales WHERE id=p_sale FOR UPDATE;
 IF r.created_by=p_actor THEN RAISE EXCEPTION 'independent approval required' USING ERRCODE='42501'; END IF;
 IF p_version IS NULL OR r.version<>p_version OR r.status<>'proposed' OR r.sale_kind<>'original' THEN RAISE EXCEPTION 'stale sale' USING ERRCODE='40001'; END IF;
 IF length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'reason required' USING ERRCODE='22023'; END IF;
 PERFORM public.sale_evidence_check(sh,r.evidence_version_id,'sale_invoice');
 UPDATE public.shipment_sales SET status='confirmed',confirmed_by=p_actor,confirmed_at=now(),decision_reason=btrim(p_reason),version=version+1 WHERE id=p_sale RETURNING * INTO r;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','sale.confirm','shipment_sale',r.id,jsonb_build_object('reason',btrim(p_reason)));
 RETURN jsonb_build_object('id',r.id,'status',r.status,'version',r.version);
END $;
CREATE FUNCTION public.sale_read(p_actor uuid,p_shipment uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $
DECLARE r public.shipment_sales%ROWTYPE; received numeric; shortfall numeric;
BEGIN
 PERFORM public.sale_actor(p_actor,p_shipment);
 SELECT * INTO r FROM public.shipment_sales WHERE shipment_id=p_shipment AND sale_kind='original';
 SELECT coalesce(sum(amount_cents),0) INTO received FROM public.shipment_sale_receipts WHERE sale_id=r.id;
 SELECT coalesce(sum(amount_cents),0) INTO shortfall FROM public.shipment_sale_shortfalls WHERE sale_id=r.id AND status='approved';
 RETURN jsonb_build_object('shipmentId',p_shipment,'operationalStage',(SELECT derived_stage FROM public.shipment_progress WHERE shipment_id=p_shipment),'sale',CASE WHEN r.id IS NULL THEN NULL ELSE jsonb_build_object('id',r.id,'status',r.status,'version',r.version,'invoiceReference',r.invoice_reference,'invoiceAmountCents',r.amount_cents::text,'receivedCents',received::text,'approvedShortfallCents',shortfall::text,'outstandingCents',greatest(r.amount_cents-received-shortfall,0)::text,'collectionStatus',CASE WHEN r.status<>'confirmed' THEN 'awaiting_sale' WHEN shortfall>0 THEN 'closed_with_shortfall' WHEN received=r.amount_cents THEN 'fully_paid' WHEN received>0 THEN 'partially_paid' ELSE 'awaiting_payment' END) END,'executionEnabled',false);
END $;
REVOKE ALL ON FUNCTION public.sale_actor(uuid,uuid),public.sale_evidence_check(uuid,uuid,text),public.sale_evidence_upload(uuid,uuid,text,text,text,bigint,text,text,text),public.sale_propose(uuid,uuid,text,date,bigint,uuid),public.sale_confirm(uuid,uuid,integer,text),public.sale_read(uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.sale_evidence_upload(uuid,uuid,text,text,text,bigint,text,text,text),public.sale_propose(uuid,uuid,text,date,bigint,uuid),public.sale_confirm(uuid,uuid,integer,text),public.sale_read(uuid,uuid) TO shehnat_api_trade;

COMMIT;
