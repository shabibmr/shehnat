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
CREATE FUNCTION public.sale_actor(p_actor uuid,p_shipment uuid) RETURNS uuid LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE manager uuid;
BEGIN
 SELECT l.manager_party_id INTO manager FROM public.shipments s JOIN public.listing_versions v ON v.id=s.listing_version_id JOIN public.listings l ON l.id=v.listing_id WHERE s.id=p_shipment AND l.approved_version_id=v.id;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF public.treasury_staff(p_actor) THEN PERFORM public.treasury_require_permission(p_actor); ELSE PERFORM public.shipment_actor(p_actor,manager); END IF;
 RETURN manager;
END $$;
CREATE FUNCTION public.sale_evidence_check(p_shipment uuid,p_doc uuid,p_type text) RETURNS void LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 PERFORM dv.id FROM public.shipment_sale_evidence e JOIN public.document_versions dv ON dv.id=e.document_version_id JOIN public.documents d ON d.id=dv.document_id WHERE e.shipment_id=p_shipment AND e.document_version_id=p_doc AND e.purpose=p_type AND d.document_type=p_type AND d.status='active' AND dv.scan_status='clean' FOR SHARE OF d,dv;
 IF NOT FOUND THEN RAISE EXCEPTION 'clean scoped evidence required' USING ERRCODE='23514'; END IF;
END $$;
CREATE FUNCTION public.sale_evidence_upload(p_actor uuid,p_shipment uuid,p_type text,p_filename text,p_mime text,p_size bigint,p_hash text,p_storage text,p_key text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE manager uuid; did uuid; vid uuid;
BEGIN
 PERFORM public.expense_context(p_shipment);
 manager:=public.sale_actor(p_actor,p_shipment);
 IF p_type IS NULL OR p_type NOT IN ('sale_invoice','sale_receipt','sale_shortfall') OR p_filename IS NULL OR length(p_filename) NOT BETWEEN 1 AND 200 OR p_mime IS NULL OR p_mime NOT IN ('application/pdf','image/jpeg','image/png') OR p_size IS NULL OR p_size NOT BETWEEN 1 AND 5242880 OR p_hash IS NULL OR p_hash !~ '^[0-9a-f]{64}$' OR p_storage IS NULL OR p_storage !~ '^[0-9a-f]{64}$' OR p_key IS NULL OR length(btrim(p_key)) NOT BETWEEN 1 AND 200 THEN RAISE EXCEPTION 'invalid evidence metadata' USING ERRCODE='22023'; END IF;
 INSERT INTO public.documents(owner_party_id,document_type,created_by) VALUES(manager,p_type,p_actor) RETURNING id INTO did;
 INSERT INTO public.document_versions(document_id,revision,original_filename,mime_type,size_bytes,sha256,storage_key,encryption_key_id,scan_status,uploaded_by) VALUES(did,1,p_filename,p_mime,p_size,p_hash,p_storage,p_key,'clean',p_actor) RETURNING id INTO vid;
 INSERT INTO public.shipment_sale_evidence VALUES(vid,p_shipment,p_type,p_actor);
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','sale.evidence_upload','document_version',vid);
 RETURN jsonb_build_object('documentVersionId',vid,'scanStatus','clean');
END $$;
-- Keep the existing posted-receipt gate closed in this first implementation slice.
-- Confirming an invoice is nonmonetary. Every invoice belongs to the approved buyer.
CREATE FUNCTION public.sale_guard_state() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF TG_OP='DELETE' THEN RAISE EXCEPTION 'sale history immutable'; END IF;
 IF TG_OP='INSERT' THEN
 IF NEW.status<>'proposed' OR NEW.confirmed_by IS NOT NULL OR NEW.confirmed_at IS NOT NULL THEN RAISE EXCEPTION 'invalid initial sale'; END IF;
 ELSE
 IF OLD.sale_kind<>'original' OR OLD.status<>'proposed' OR NEW.status NOT IN ('proposed','confirmed') OR NEW.version<>OLD.version+1 OR (to_jsonb(OLD)-'status'-'version'-'confirmed_by'-'confirmed_at'-'decision_reason'-'invoice_reference'-'invoice_date'-'amount_cents'-'evidence_version_id') IS DISTINCT FROM (to_jsonb(NEW)-'status'-'version'-'confirmed_by'-'confirmed_at'-'decision_reason'-'invoice_reference'-'invoice_date'-'amount_cents'-'evidence_version_id') THEN RAISE EXCEPTION 'invalid sale transition'; END IF;
 END IF;
 IF NEW.status='confirmed' AND (NEW.confirmed_by IS NULL OR NEW.confirmed_by=NEW.created_by OR NEW.confirmed_at IS NULL OR NEW.invoice_date IS NULL OR NEW.evidence_version_id IS NULL OR length(btrim(coalesce(NEW.invoice_reference,''))) NOT BETWEEN 1 AND 200) THEN RAISE EXCEPTION 'independent confirmed sale required'; END IF;
 RETURN NEW;
END $$;
DROP TRIGGER gate_shipment_sales ON public.shipment_sales;
CREATE TRIGGER gate_shipment_sales BEFORE INSERT OR UPDATE OR DELETE ON public.shipment_sales FOR EACH ROW EXECUTE FUNCTION public.sale_guard_state();
CREATE FUNCTION public.sale_propose(p_actor uuid,p_shipment uuid,p_invoice text,p_date date,p_amount bigint,p_doc uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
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
END $$;
CREATE FUNCTION public.sale_confirm(p_actor uuid,p_sale uuid,p_version integer,p_reason text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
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
END $$;
CREATE FUNCTION public.sale_read(p_actor uuid,p_shipment uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE r public.shipment_sales%ROWTYPE; received numeric; shortfall numeric;
BEGIN
 PERFORM public.sale_actor(p_actor,p_shipment);
 SELECT * INTO r FROM public.shipment_sales WHERE shipment_id=p_shipment AND sale_kind='original';
 SELECT coalesce(sum(amount_cents),0) INTO received FROM public.shipment_sale_receipts WHERE sale_id=r.id;
 SELECT coalesce(sum(amount_cents),0) INTO shortfall FROM public.shipment_sale_shortfalls WHERE sale_id=r.id AND status='approved';
 RETURN jsonb_build_object('shipmentId',p_shipment,'operationalStage',(SELECT derived_stage FROM public.shipment_progress WHERE shipment_id=p_shipment),'collection',public.sale_collection_projection(p_shipment),'sale',CASE WHEN r.id IS NULL THEN NULL ELSE jsonb_build_object('id',r.id,'status',r.status,'version',r.version,'invoiceReference',r.invoice_reference,'invoiceDate',r.invoice_date,'evidenceVersionId',r.evidence_version_id,'decisionReason',r.decision_reason,'expectedSaleCents',(SELECT expected_sale_cents::text FROM public.shipments WHERE id=p_shipment),'confirmedAt',r.confirmed_at,'invoiceAmountCents',r.amount_cents::text,'receivedCents',received::text,'approvedShortfallCents',shortfall::text,'outstandingCents',greatest(r.amount_cents-received-shortfall,0)::text,'collectionStatus',CASE WHEN r.status<>'confirmed' THEN 'awaiting_sale' WHEN shortfall>0 THEN 'closed_with_shortfall' WHEN received=r.amount_cents THEN 'fully_paid' WHEN EXISTS(SELECT 1 FROM public.shipment_sale_shortfalls x WHERE x.sale_id=r.id AND x.status='proposed') THEN 'shortfall_under_review' WHEN received>0 THEN 'partially_paid' ELSE 'awaiting_payment' END) END,'executionEnabled',public.sale_receipts_enabled() AND public.internal_funding_enabled());
END $$;
REVOKE ALL ON FUNCTION public.sale_actor(uuid,uuid),public.sale_evidence_check(uuid,uuid,text),public.sale_evidence_upload(uuid,uuid,text,text,text,bigint,text,text,text),public.sale_propose(uuid,uuid,text,date,bigint,uuid),public.sale_confirm(uuid,uuid,integer,text),public.sale_read(uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.sale_evidence_upload(uuid,uuid,text,text,text,bigint,text,text,text),public.sale_propose(uuid,uuid,text,date,bigint,uuid),public.sale_confirm(uuid,uuid,integer,text),public.sale_read(uuid,uuid) TO shehnat_api_trade;


-- Operator-managed approved receiving account identifiers; no synthetic account seeded.
CREATE TABLE public.sale_receiving_accounts(account_ref text PRIMARY KEY CHECK(length(btrim(account_ref)) BETWEEN 1 AND 200),is_active boolean NOT NULL DEFAULT true);
ALTER TABLE public.sale_receiving_accounts ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.sale_receiving_accounts FROM PUBLIC;
ALTER TABLE public.shipment_receipt_requests ADD COLUMN request_key text;
CREATE UNIQUE INDEX uq_sale_receipt_request_key ON public.shipment_receipt_requests(created_by,request_key) WHERE request_key IS NOT NULL;
CREATE FUNCTION public.sale_receipt_submit(p_actor uuid,p_sale uuid,p_amount bigint,p_received timestamptz,p_account text,p_ref text,p_payer text,p_doc uuid,p_key text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE sh uuid; s public.shipment_sales%ROWTYPE; q public.shipment_receipt_requests%ROWTYPE; total numeric;
BEGIN
 SELECT shipment_id INTO sh FROM public.shipment_sales WHERE id=p_sale;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 PERFORM public.expense_context(sh);
 PERFORM public.sale_actor(p_actor,sh);
 SELECT * INTO s FROM public.shipment_sales WHERE id=p_sale FOR UPDATE;
 IF p_amount IS NULL OR p_amount NOT BETWEEN 1 AND 100000000000 OR p_received IS NULL OR p_received>now() OR length(btrim(coalesce(p_account,''))) NOT BETWEEN 1 AND 200 OR length(btrim(coalesce(p_ref,''))) NOT BETWEEN 1 AND 200 OR length(btrim(coalesce(p_payer,''))) NOT BETWEEN 1 AND 200 OR p_key IS NULL OR p_key !~ '^[A-Za-z0-9_.:-]{1,100}$' THEN RAISE EXCEPTION 'invalid receipt' USING ERRCODE='22023'; END IF;
 SELECT * INTO q FROM public.shipment_receipt_requests WHERE created_by=p_actor AND request_key=p_key;
 IF FOUND THEN
 IF q.sale_id<>p_sale OR q.amount_cents<>p_amount OR q.received_at<>p_received OR q.receiving_account_ref<>btrim(p_account) OR q.external_reference<>lower(btrim(p_ref)) OR q.payer_name<>btrim(p_payer) OR q.evidence_version_id<>p_doc THEN RAISE EXCEPTION 'receipt replay conflict' USING ERRCODE='40001'; END IF;
 RETURN jsonb_build_object('id',q.id,'status',CASE WHEN q.status='pending' AND EXISTS(SELECT 1 FROM public.sale_payment_exceptions WHERE request_id=q.id) THEN 'reconciliation_required' ELSE q.status END,'version',q.version,'replayed',true);
 END IF;
 IF s.status<>'confirmed' OR EXISTS(SELECT 1 FROM public.shipment_sale_shortfalls WHERE sale_id=p_sale AND status='approved') THEN RAISE EXCEPTION 'collection unavailable' USING ERRCODE='40001'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.sale_receiving_accounts WHERE account_ref=btrim(p_account) AND is_active) THEN RAISE EXCEPTION 'receiving account not approved' USING ERRCODE='23514'; END IF;
 PERFORM public.sale_evidence_check(sh,p_doc,'sale_receipt');
 SELECT coalesce(sum(amount_cents),0) INTO total FROM public.shipment_sale_receipts WHERE sale_id=p_sale;
 -- Overpayment is recorded after durable request insertion, without ledger posting.
 IF EXISTS(SELECT 1 FROM public.sale_external_payment_registry WHERE receiving_account_ref=btrim(p_account) AND external_reference=lower(btrim(p_ref))) THEN RAISE EXCEPTION 'duplicate external payment' USING ERRCODE='23505'; END IF;
 INSERT INTO public.shipment_receipt_requests(sale_id,amount_cents,received_at,receiving_account_ref,external_reference,payer_name,evidence_version_id,created_by,request_key) VALUES(p_sale,p_amount,p_received,btrim(p_account),lower(btrim(p_ref)),btrim(p_payer),p_doc,p_actor,p_key) RETURNING * INTO q;
 IF total+p_amount>s.amount_cents THEN
 UPDATE public.shipment_sale_shortfalls SET status='stale' WHERE sale_id=p_sale AND status='proposed';
 RETURN public.sale_record_overpayment(q.id,p_actor,greatest(s.amount_cents-total,0)::bigint,'submission');
 END IF;
 UPDATE public.shipment_sale_shortfalls SET status='stale' WHERE sale_id=p_sale AND status='proposed';
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','receipt.submit','shipment_receipt_request',q.id);
 RETURN jsonb_build_object('id',q.id,'status',q.status,'version',q.version,'replayed',false);
END $$;
CREATE FUNCTION public.sale_receipt_guard() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF NOT public.sale_receipts_enabled() OR NOT public.internal_funding_enabled() OR NOT EXISTS(
 SELECT 1 FROM public.shipment_sales s JOIN public.shipments sh ON sh.id=s.shipment_id JOIN public.listings l ON l.approved_version_id=sh.listing_version_id JOIN public.ledger_accounts a ON a.listing_id=l.id AND a.kind='escrow'
 JOIN public.ledger_transactions t ON t.id=NEW.ledger_transaction_id JOIN public.shipment_receipt_requests q ON q.id::text=t.reference AND q.sale_id=s.id
 WHERE s.id=NEW.sale_id AND s.shipment_id=NEW.shipment_id AND s.status='confirmed' AND l.status='live' AND q.status='pending' AND q.amount_cents=NEW.amount_cents AND q.received_at=NEW.received_at AND q.external_reference=NEW.receipt_reference AND q.created_by<>NEW.created_by
 AND t.kind='shipment_sale_receipt' AND t.status='posted' AND t.created_by=NEW.created_by AND t.idempotency_key='sale-receipt:'||q.id
 AND (SELECT count(*) FROM public.ledger_entries WHERE transaction_id=t.id)=2
 AND EXISTS(SELECT 1 FROM public.ledger_entries WHERE transaction_id=t.id AND account_id=a.id AND amount_cents=NEW.amount_cents)
 AND EXISTS(SELECT 1 FROM public.ledger_entries e JOIN public.ledger_accounts ext ON ext.id=e.account_id WHERE e.transaction_id=t.id AND e.account_id=NEW.external_account_id AND ext.code='external:clearing' AND ext.kind='external' AND e.amount_cents=-NEW.amount_cents)
 ) THEN RAISE EXCEPTION 'invalid receipt journal'; END IF;
 RETURN NEW;
END $$;
DROP TRIGGER gate_shipment_sale_receipts ON public.shipment_sale_receipts;
CREATE TRIGGER gate_shipment_sale_receipts BEFORE INSERT ON public.shipment_sale_receipts FOR EACH ROW EXECUTE FUNCTION public.sale_receipt_guard();
CREATE FUNCTION public.sale_receipt_decide(p_actor uuid,p_request uuid,p_version integer,p_action text,p_reason text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE sh uuid; lid uuid; sid uuid; q public.shipment_receipt_requests%ROWTYPE; s public.shipment_sales%ROWTYPE; total numeric; esc uuid; ext uuid; j uuid; rid uuid;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_action IS NULL OR p_action NOT IN ('confirm','reject','return') OR p_version IS NULL OR p_version<1 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid decision' USING ERRCODE='22023'; END IF;
 SELECT s1.shipment_id,s1.id INTO sh,sid FROM public.shipment_receipt_requests q1 JOIN public.shipment_sales s1 ON s1.id=q1.sale_id WHERE q1.id=p_request;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 lid:=public.expense_context(sh);
 SELECT * INTO s FROM public.shipment_sales WHERE id=sid FOR UPDATE;
 SELECT * INTO q FROM public.shipment_receipt_requests WHERE id=p_request FOR UPDATE;
 IF q.created_by=p_actor THEN RAISE EXCEPTION 'independent finance required' USING ERRCODE='42501'; END IF;
 IF q.status='confirmed' AND p_action='confirm' AND q.decided_by=p_actor AND q.version=p_version+1 AND q.reason=btrim(p_reason) THEN
 RETURN jsonb_build_object('id',q.id,'status',q.status,'version',q.version,'receiptId',q.posted_receipt_id,'journalId',(SELECT ledger_transaction_id FROM public.shipment_sale_receipts WHERE id=q.posted_receipt_id),'replayed',true);
 END IF;
 IF (q.status<>'pending' AND NOT (q.status='returned' AND p_action='reject')) OR q.version<>p_version OR s.status<>'confirmed' THEN RAISE EXCEPTION 'stale receipt' USING ERRCODE='40001'; END IF;
 IF EXISTS(SELECT 1 FROM public.sale_payment_exceptions WHERE request_id=q.id AND EXISTS(SELECT 1 FROM public.sale_payment_exception_verifications v WHERE v.request_id=q.id)) AND p_action<>'confirm' THEN RAISE EXCEPTION 'verified overpayment requires dedicated reconciliation' USING ERRCODE='23514'; END IF;
 IF EXISTS(SELECT 1 FROM public.sale_payment_exceptions WHERE request_id=q.id) AND p_action='return' THEN RAISE EXCEPTION 'overpayment requires reconciliation' USING ERRCODE='23514'; END IF;
 IF p_action='confirm' THEN
 IF NOT public.sale_receipts_enabled() OR NOT public.internal_funding_enabled() THEN RAISE EXCEPTION 'sale receipt disabled' USING ERRCODE='55000'; END IF;
 IF EXISTS(SELECT 1 FROM public.shipment_sale_shortfalls WHERE sale_id=s.id AND status='approved') OR EXISTS(SELECT 1 FROM public.settlements WHERE listing_id=lid) THEN RAISE EXCEPTION 'collection closed' USING ERRCODE='40001'; END IF;
 PERFORM public.sale_evidence_check(sh,q.evidence_version_id,'sale_receipt');
 PERFORM 1 FROM public.sale_receiving_accounts WHERE account_ref=q.receiving_account_ref AND is_active FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'receiving account not approved' USING ERRCODE='23514'; END IF;
 IF EXISTS(SELECT 1 FROM public.external_incoming_payment_claims WHERE account_namespace=q.receiving_account_ref AND normalized_reference=q.external_reference) THEN RAISE EXCEPTION 'duplicate external payment' USING ERRCODE='23505'; END IF;
 IF EXISTS(SELECT 1 FROM public.sale_payment_exception_verifications v JOIN public.shipment_receipt_requests e ON e.id=v.request_id WHERE e.id<>q.id AND e.receiving_account_ref=q.receiving_account_ref AND e.external_reference=q.external_reference) THEN RAISE EXCEPTION 'payment already under verified reconciliation' USING ERRCODE='23505'; END IF;
 SELECT coalesce(sum(amount_cents),0) INTO total FROM public.shipment_sale_receipts WHERE sale_id=s.id;
 IF total+q.amount_cents>s.amount_cents THEN RETURN public.sale_record_overpayment(q.id,p_actor,greatest(s.amount_cents-total,0)::bigint,'verification'); END IF;
 IF EXISTS(SELECT 1 FROM public.sale_payment_exceptions WHERE request_id=q.id) THEN RAISE EXCEPTION 'exception requires dedicated reconciliation' USING ERRCODE='23514'; END IF;
 
 SELECT id INTO esc FROM public.ledger_accounts WHERE listing_id=lid AND kind='escrow';
 SELECT id INTO ext FROM public.ledger_accounts WHERE code='external:clearing' AND kind='external';
 IF esc IS NULL OR ext IS NULL THEN RAISE EXCEPTION 'receipt accounts missing'; END IF;
 j:=public.ledger_post('shipment_sale_receipt','sale-receipt:'||q.id,jsonb_build_array(jsonb_build_object('account_id',ext,'amount_cents',(-q.amount_cents)::text),jsonb_build_object('account_id',esc,'amount_cents',q.amount_cents::text)),q.id::text,NULL,p_actor);
 INSERT INTO public.shipment_sale_receipts(sale_id,shipment_id,amount_cents,external_account_id,ledger_transaction_id,receipt_reference,received_at,created_by) VALUES(s.id,sh,q.amount_cents,ext,j,q.external_reference,q.received_at,p_actor) RETURNING id INTO rid;
 INSERT INTO public.sale_external_payment_registry VALUES(q.receiving_account_ref,q.external_reference,rid);
 UPDATE public.shipment_sale_shortfalls SET status='stale' WHERE sale_id=s.id AND status='proposed';
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,payload) VALUES('sale.receipt_confirmed','shipment_sale',s.id,'sale-receipt:'||q.id,jsonb_build_object('receiptId',rid,'amountCents',q.amount_cents::text));
 END IF;
 UPDATE public.shipment_receipt_requests SET status=CASE p_action WHEN 'confirm' THEN 'confirmed' WHEN 'reject' THEN 'rejected' ELSE 'returned' END,version=version+1,decided_by=p_actor,decided_at=now(),reason=btrim(p_reason),posted_receipt_id=rid WHERE id=q.id RETURNING * INTO q;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','receipt.'||p_action,'shipment_receipt_request',q.id,jsonb_build_object('reason',btrim(p_reason),'journalId',j));
 RETURN jsonb_build_object('id',q.id,'status',q.status,'version',q.version,'receiptId',rid,'journalId',j,'replayed',false);
END $$;
CREATE FUNCTION public.sale_shortfall_propose(p_actor uuid,p_sale uuid,p_version integer,p_reason text,p_doc uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE sh uuid; lid uuid; manager uuid; s public.shipment_sales%ROWTYPE; total numeric; q public.shipment_sale_shortfalls%ROWTYPE;
BEGIN
 SELECT shipment_id INTO sh FROM public.shipment_sales WHERE id=p_sale;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 lid:=public.expense_context(sh);
 SELECT manager_party_id INTO manager FROM public.listings WHERE id=lid;
 IF public.shipment_actor(p_actor,manager)<>'operations' THEN RAISE EXCEPTION 'operations required' USING ERRCODE='42501'; END IF;
 SELECT * INTO s FROM public.shipment_sales WHERE id=p_sale FOR UPDATE;
 IF s.status<>'confirmed' OR s.version IS DISTINCT FROM p_version OR EXISTS(SELECT 1 FROM public.settlements WHERE listing_id=lid) THEN RAISE EXCEPTION 'stale sale' USING ERRCODE='40001'; END IF;
 IF length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'reason required' USING ERRCODE='22023'; END IF;
 PERFORM public.sale_evidence_check(sh,p_doc,'sale_shortfall');
 SELECT coalesce(sum(amount_cents),0) INTO total FROM public.shipment_sale_receipts WHERE sale_id=s.id;
 IF total<=0 OR total>=s.amount_cents OR EXISTS(SELECT 1 FROM public.shipment_receipt_requests WHERE sale_id=s.id AND status IN ('pending','returned')) THEN RAISE EXCEPTION 'shortfall not eligible' USING ERRCODE='23514'; END IF;
 INSERT INTO public.shipment_sale_shortfalls(sale_id,amount_cents,receipt_snapshot_cents,sale_version,reason,evidence_version_id,requested_by) VALUES(s.id,s.amount_cents-total,total,s.version,btrim(p_reason),p_doc,p_actor) RETURNING * INTO q;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','shortfall.propose','shipment_sale_shortfall',q.id);
 RETURN jsonb_build_object('id',q.id,'status',q.status,'amountCents',q.amount_cents::text);
END $$;
CREATE FUNCTION public.sale_shortfall_decide(p_actor uuid,p_shortfall uuid,p_action text,p_reason text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE sh uuid; lid uuid; sid uuid; q public.shipment_sale_shortfalls%ROWTYPE; s public.shipment_sales%ROWTYPE; total numeric;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_action IS NULL OR p_action NOT IN ('approve','reject','reopen') OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid decision' USING ERRCODE='22023'; END IF;
 SELECT s1.shipment_id,s1.id INTO sh,sid FROM public.shipment_sale_shortfalls q1 JOIN public.shipment_sales s1 ON s1.id=q1.sale_id WHERE q1.id=p_shortfall;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 lid:=public.expense_context(sh);
 SELECT * INTO s FROM public.shipment_sales WHERE id=sid FOR UPDATE;
 SELECT * INTO q FROM public.shipment_sale_shortfalls WHERE id=p_shortfall FOR UPDATE;
 IF q.requested_by=p_actor THEN RAISE EXCEPTION 'independent approval required' USING ERRCODE='42501'; END IF;
 IF EXISTS(SELECT 1 FROM public.settlements WHERE listing_id=lid) OR s.status<>'confirmed' THEN RAISE EXCEPTION 'collection unavailable' USING ERRCODE='40001'; END IF;
 IF p_action='reopen' AND q.status='approved' THEN
 UPDATE public.shipment_sale_shortfalls SET status='reopened' WHERE id=q.id RETURNING * INTO q;
 ELSIF p_action IN ('approve','reject') AND q.status='proposed' THEN
 IF p_action='approve' THEN
 SELECT coalesce(sum(amount_cents),0) INTO total FROM public.shipment_sale_receipts WHERE sale_id=s.id;
 IF total<>q.receipt_snapshot_cents OR s.amount_cents-total<>q.amount_cents OR s.version<>q.sale_version OR EXISTS(SELECT 1 FROM public.shipment_receipt_requests WHERE sale_id=s.id AND status IN ('pending','returned')) THEN RAISE EXCEPTION 'stale shortfall' USING ERRCODE='40001'; END IF;
 PERFORM public.sale_evidence_check(sh,q.evidence_version_id,'sale_shortfall');
 END IF;
 UPDATE public.shipment_sale_shortfalls SET status=CASE p_action WHEN 'approve' THEN 'approved' ELSE 'rejected' END,decided_by=p_actor,decided_at=now() WHERE id=q.id RETURNING * INTO q;
 ELSE RAISE EXCEPTION 'invalid shortfall state' USING ERRCODE='40001'; END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','shortfall.'||p_action,'shipment_sale_shortfall',q.id,jsonb_build_object('reason',btrim(p_reason)));
 RETURN jsonb_build_object('id',q.id,'status',q.status,'amountCents',q.amount_cents::text);
END $$;
REVOKE ALL ON FUNCTION public.sale_receipt_submit(uuid,uuid,bigint,timestamptz,text,text,text,uuid,text),public.sale_receipt_decide(uuid,uuid,integer,text,text),public.sale_shortfall_propose(uuid,uuid,integer,text,uuid),public.sale_shortfall_decide(uuid,uuid,text,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.sale_receipt_submit(uuid,uuid,bigint,timestamptz,text,text,text,uuid,text),public.sale_receipt_decide(uuid,uuid,integer,text,text),public.sale_shortfall_propose(uuid,uuid,integer,text,uuid),public.sale_shortfall_decide(uuid,uuid,text,text) TO shehnat_api_trade;


CREATE FUNCTION public.sale_evidence_read(p_actor uuid,p_shipment uuid,p_doc uuid,p_trace text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE v public.document_versions%ROWTYPE;
BEGIN
 PERFORM public.sale_actor(p_actor,p_shipment);
 IF length(btrim(coalesce(p_trace,''))) NOT BETWEEN 1 AND 200 THEN RAISE EXCEPTION 'invalid trace' USING ERRCODE='22023'; END IF;
 SELECT dv.* INTO v FROM public.shipment_sale_evidence e JOIN public.document_versions dv ON dv.id=e.document_version_id JOIN public.documents d ON d.id=dv.document_id WHERE e.shipment_id=p_shipment AND e.document_version_id=p_doc AND d.status='active' AND dv.scan_status='clean' AND (e.purpose='sale_invoice' OR public.treasury_staff(p_actor) OR e.uploaded_by=p_actor) FOR SHARE OF dv,d;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 INSERT INTO public.document_access_logs(document_version_id,actor_id,action,request_id) VALUES(v.id,p_actor,'download',p_trace);
 RETURN jsonb_build_object('storageKey',v.storage_key,'keyId',v.encryption_key_id,'sha256',v.sha256,'sizeBytes',v.size_bytes::text,'mimeType',v.mime_type);
END $$;
CREATE FUNCTION public.sale_receipt_list(p_actor uuid,p_sale uuid,p_offset integer) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE sh uuid; items jsonb; finance boolean;
BEGIN
 SELECT shipment_id INTO sh FROM public.shipment_sales WHERE id=p_sale;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 PERFORM public.sale_actor(p_actor,sh);
 IF p_offset IS NULL OR p_offset NOT BETWEEN 0 AND 100000 THEN RAISE EXCEPTION 'invalid offset' USING ERRCODE='22023'; END IF;
 finance:=public.treasury_staff(p_actor);
 SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY x.created_at DESC,x.id DESC),'[]'::jsonb) INTO items FROM
 (SELECT q.id,CASE WHEN q.status='pending' AND EXISTS(SELECT 1 FROM public.sale_payment_exceptions e WHERE e.request_id=q.id) THEN 'reconciliation_required' ELSE q.status END status,q.version,q.amount_cents::text,q.received_at,q.created_at,q.posted_receipt_id,CASE WHEN finance OR q.created_by=p_actor THEN q.external_reference END external_reference,CASE WHEN finance OR q.created_by=p_actor THEN q.evidence_version_id END evidence_version_id,CASE WHEN finance OR q.created_by=p_actor THEN q.receiving_account_ref END receiving_account_ref,CASE WHEN finance OR q.created_by=p_actor THEN q.payer_name END payer_name,CASE WHEN finance OR q.created_by=p_actor THEN q.reason END decision_reason,q.decided_at FROM public.shipment_receipt_requests q WHERE q.sale_id=p_sale AND (finance OR q.created_by=p_actor OR q.status='confirmed') ORDER BY q.created_at DESC,q.id DESC OFFSET p_offset LIMIT 101) x;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(items)>100 THEN items-100 ELSE items END,'hasMore',jsonb_array_length(items)>100);
END $$;
CREATE FUNCTION public.sale_receipt_correct(p_actor uuid,p_request uuid,p_version integer,p_doc uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE sh uuid; q public.shipment_receipt_requests%ROWTYPE;
BEGIN
 SELECT s.shipment_id INTO sh FROM public.shipment_receipt_requests r JOIN public.shipment_sales s ON s.id=r.sale_id WHERE r.id=p_request;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 PERFORM public.expense_context(sh); PERFORM public.sale_actor(p_actor,sh);
 SELECT * INTO q FROM public.shipment_receipt_requests WHERE id=p_request FOR UPDATE;
 IF q.created_by<>p_actor THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF q.status<>'returned' OR q.version IS DISTINCT FROM p_version OR EXISTS(SELECT 1 FROM public.shipment_sale_shortfalls WHERE sale_id=q.sale_id AND status='approved') THEN RAISE EXCEPTION 'stale receipt' USING ERRCODE='40001'; END IF;
 PERFORM public.sale_evidence_check(sh,p_doc,'sale_receipt');
 UPDATE public.shipment_receipt_requests SET status='pending',evidence_version_id=p_doc,version=version+1,decided_by=NULL,decided_at=NULL,reason=NULL WHERE id=q.id RETURNING * INTO q;
 UPDATE public.shipment_sale_shortfalls SET status='stale' WHERE sale_id=q.sale_id AND status='proposed';
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','receipt.correct','shipment_receipt_request',q.id);
 RETURN jsonb_build_object('id',q.id,'status',q.status,'version',q.version);
END $$;
REVOKE ALL ON FUNCTION public.sale_evidence_read(uuid,uuid,uuid,text),public.sale_receipt_list(uuid,uuid,integer),public.sale_receipt_correct(uuid,uuid,integer,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.sale_evidence_read(uuid,uuid,uuid,text),public.sale_receipt_list(uuid,uuid,integer),public.sale_receipt_correct(uuid,uuid,integer,uuid) TO shehnat_api_trade;


-- Returned invoice corrections preserve the original sale identity and audit history.
ALTER TABLE public.shipment_sales DROP CONSTRAINT shipment_sales_status_check;
ALTER TABLE public.shipment_sales ADD CONSTRAINT shipment_sales_status_check CHECK(status IN ('draft','proposed','returned','confirmed','void'));
CREATE OR REPLACE FUNCTION public.sale_guard_state() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF TG_OP='DELETE' THEN RAISE EXCEPTION 'sale history immutable'; END IF;
 IF TG_OP='INSERT' THEN
 IF NEW.status NOT IN ('draft','proposed') OR NEW.confirmed_by IS NOT NULL OR NEW.confirmed_at IS NOT NULL THEN RAISE EXCEPTION 'invalid initial sale'; END IF;
 ELSE
 IF OLD.sale_kind<>'original' OR NEW.version<>OLD.version+1 OR NOT ((OLD.status IN ('draft','returned') AND NEW.status='proposed') OR (OLD.status='proposed' AND NEW.status IN ('returned','confirmed'))) OR (to_jsonb(OLD)-'status'-'version'-'confirmed_by'-'confirmed_at'-'decision_reason'-'invoice_reference'-'invoice_date'-'amount_cents'-'evidence_version_id') IS DISTINCT FROM (to_jsonb(NEW)-'status'-'version'-'confirmed_by'-'confirmed_at'-'decision_reason'-'invoice_reference'-'invoice_date'-'amount_cents'-'evidence_version_id') THEN RAISE EXCEPTION 'invalid sale transition'; END IF;
 IF OLD.status='proposed' AND (NEW.invoice_reference IS DISTINCT FROM OLD.invoice_reference OR NEW.invoice_date IS DISTINCT FROM OLD.invoice_date OR NEW.amount_cents IS DISTINCT FROM OLD.amount_cents OR NEW.evidence_version_id IS DISTINCT FROM OLD.evidence_version_id) THEN RAISE EXCEPTION 'reviewed invoice immutable'; END IF;
 END IF;
 IF NEW.status='confirmed' AND (NEW.confirmed_by IS NULL OR NEW.confirmed_by=NEW.created_by OR NEW.confirmed_at IS NULL OR NEW.invoice_date IS NULL OR NEW.evidence_version_id IS NULL OR length(btrim(coalesce(NEW.invoice_reference,''))) NOT BETWEEN 1 AND 200) THEN RAISE EXCEPTION 'independent confirmed sale required'; END IF;
 RETURN NEW;
END $$;
CREATE FUNCTION public.sale_return(p_actor uuid,p_sale uuid,p_version integer,p_reason text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE sh uuid; r public.shipment_sales%ROWTYPE;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 SELECT shipment_id INTO sh FROM public.shipment_sales WHERE id=p_sale;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 PERFORM public.expense_context(sh);
 SELECT * INTO r FROM public.shipment_sales WHERE id=p_sale FOR UPDATE;
 IF r.created_by=p_actor THEN RAISE EXCEPTION 'independent approval required' USING ERRCODE='42501'; END IF;
 IF r.status<>'proposed' OR r.version IS DISTINCT FROM p_version OR r.sale_kind<>'original' THEN RAISE EXCEPTION 'stale sale' USING ERRCODE='40001'; END IF;
 IF length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'reason required' USING ERRCODE='22023'; END IF;
 UPDATE public.shipment_sales SET status='returned',decision_reason=btrim(p_reason),version=version+1 WHERE id=p_sale RETURNING * INTO r;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','sale.return','shipment_sale',r.id,jsonb_build_object('reason',btrim(p_reason),'version',r.version));
 RETURN jsonb_build_object('id',r.id,'status',r.status,'version',r.version);
END $$;
CREATE FUNCTION public.sale_resubmit(p_actor uuid,p_sale uuid,p_version integer,p_invoice text,p_date date,p_amount bigint,p_doc uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE sh uuid; manager uuid; r public.shipment_sales%ROWTYPE; before jsonb;
BEGIN
 SELECT shipment_id INTO sh FROM public.shipment_sales WHERE id=p_sale;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 PERFORM public.expense_context(sh);
 manager:=public.sale_actor(p_actor,sh);
 PERFORM public.shipment_actor(p_actor,manager);
 SELECT * INTO r FROM public.shipment_sales WHERE id=p_sale FOR UPDATE;
 IF r.created_by<>p_actor THEN RAISE EXCEPTION 'sale maker required' USING ERRCODE='42501'; END IF;
 IF r.status NOT IN ('draft','returned') OR r.version IS DISTINCT FROM p_version OR r.sale_kind<>'original' THEN RAISE EXCEPTION 'stale sale' USING ERRCODE='40001'; END IF;
 IF length(btrim(coalesce(p_invoice,''))) NOT BETWEEN 1 AND 200 OR p_date IS NULL OR p_date>current_date OR p_amount IS NULL OR p_amount NOT BETWEEN 1 AND 100000000000 THEN RAISE EXCEPTION 'invalid invoice' USING ERRCODE='22023'; END IF;
 PERFORM public.sale_evidence_check(sh,p_doc,'sale_invoice');
 before:=jsonb_build_object('invoiceReference',r.invoice_reference,'amountCents',r.amount_cents::text,'invoiceDate',r.invoice_date,'evidenceVersionId',r.evidence_version_id);
 UPDATE public.shipment_sales SET status='proposed',invoice_reference=btrim(p_invoice),invoice_date=p_date,amount_cents=p_amount,evidence_version_id=p_doc,version=version+1 WHERE id=p_sale RETURNING * INTO r;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','sale.resubmit','shipment_sale',r.id,jsonb_build_object('before',before,'version',r.version));
 RETURN jsonb_build_object('id',r.id,'status',r.status,'version',r.version);
END $$;
CREATE FUNCTION public.sale_collection_projection(p_shipment uuid) RETURNS jsonb LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT coalesce((SELECT jsonb_build_object('expectedSaleCents',sh.expected_sale_cents::text,'invoiceAmountCents',s.amount_cents::text,'receivedCents',r.total::text,'approvedShortfallCents',f.total::text,'outstandingCents',greatest(s.amount_cents-r.total-f.total,0)::text,'collectionStatus',CASE WHEN f.total>0 THEN 'closed_with_shortfall' WHEN r.total=s.amount_cents THEN 'fully_paid' WHEN EXISTS(SELECT 1 FROM public.shipment_sale_shortfalls q WHERE q.sale_id=s.id AND q.status='proposed') THEN 'shortfall_under_review' WHEN r.total>0 THEN 'partially_paid' ELSE 'awaiting_payment' END,'collectionClosed',r.total+f.total=s.amount_cents AND NOT EXISTS(SELECT 1 FROM public.shipment_receipt_requests q WHERE q.sale_id=s.id AND q.status IN ('pending','returned')))
 FROM public.shipment_sales s JOIN public.shipments sh ON sh.id=s.shipment_id CROSS JOIN LATERAL(SELECT coalesce(sum(amount_cents),0) total FROM public.shipment_sale_receipts WHERE sale_id=s.id) r CROSS JOIN LATERAL(SELECT coalesce(sum(amount_cents),0) total FROM public.shipment_sale_shortfalls WHERE sale_id=s.id AND status='approved') f WHERE s.shipment_id=p_shipment AND s.sale_kind='original' AND s.status='confirmed'),jsonb_build_object('collectionStatus','awaiting_sale','collectionClosed',false))
$$;
CREATE FUNCTION public.sale_listing_reconciliation(p_actor uuid,p_listing uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE l public.listings%ROWTYPE; cap numeric; receipts numeric; expenses numeric; refunds numeric; actual numeric; expected numeric; items jsonb; blockers text[]:=ARRAY[]::text[];
BEGIN
 SELECT * INTO l FROM public.listings WHERE id=p_listing AND approved_version_id IS NOT NULL FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF public.treasury_staff(p_actor) THEN PERFORM public.treasury_require_permission(p_actor); ELSIF public.shipment_actor(p_actor,l.manager_party_id)<>'operations' THEN RAISE EXCEPTION 'staff required' USING ERRCODE='42501'; END IF;
 SELECT raised_cents,refunded_cents INTO cap,refunds FROM public.listing_capital_summary WHERE listing_id=p_listing;
 SELECT paid_expense_cents,received_sale_cents INTO expenses,receipts FROM public.listing_trade_finance_summary WHERE listing_version_id=l.approved_version_id;
 SELECT b.balance_cents INTO actual FROM public.ledger_accounts a JOIN public.ledger_balances b ON b.account_id=a.id WHERE a.listing_id=p_listing AND a.kind='escrow';
 expected:=cap+receipts-expenses-refunds;
 SELECT coalesce(jsonb_agg(jsonb_build_object('shipmentId',sh.id,'operationalStage',coalesce(sp.derived_stage,0),'collection',public.sale_collection_projection(sh.id)) ORDER BY sh.shipment_number),'[]'::jsonb) INTO items FROM public.shipments sh LEFT JOIN public.shipment_progress sp ON sp.shipment_id=sh.id WHERE sh.listing_version_id=l.approved_version_id;
 IF l.status<>'live' THEN blockers:=array_append(blockers,'listing_not_live'); END IF;
 IF actual IS DISTINCT FROM expected THEN blockers:=array_append(blockers,'escrow_mismatch'); END IF;
 IF EXISTS(SELECT 1 FROM public.shipments sh LEFT JOIN public.shipment_progress sp ON sp.shipment_id=sh.id WHERE sh.listing_version_id=l.approved_version_id AND (coalesce(sp.derived_stage,0)<>5 OR (public.sale_collection_projection(sh.id)->>'collectionClosed') IS DISTINCT FROM 'true')) THEN blockers:=array_append(blockers,'shipment_or_collection_open'); END IF;
 IF EXISTS(SELECT 1 FROM public.shipment_expenses e JOIN public.shipments sh ON sh.id=e.shipment_id WHERE sh.listing_version_id=l.approved_version_id AND e.status IN ('proposed','approved')) THEN blockers:=array_append(blockers,'unresolved_expense'); END IF;
 IF EXISTS(SELECT 1 FROM public.listing_cancellations WHERE listing_id=p_listing AND status IN ('proposed','approved','executed')) THEN blockers:=array_append(blockers,'cancellation_pending_or_executed'); END IF;
 IF EXISTS(SELECT 1 FROM public.sale_payment_exceptions e JOIN public.shipment_receipt_requests q ON q.id=e.request_id JOIN public.shipment_sales z ON z.id=e.sale_id JOIN public.shipments sh ON sh.id=z.shipment_id WHERE sh.listing_version_id=l.approved_version_id AND q.status<>'rejected') THEN blockers:=array_append(blockers,'payment_reconciliation_open'); END IF;
 IF EXISTS(SELECT 1 FROM public.settlements WHERE listing_id=p_listing) THEN blockers:=array_append(blockers,'settlement_already_exists'); END IF;
 RETURN jsonb_build_object('listingId',p_listing,'capitalCents',cap::text,'refundCents',refunds::text,'receivedCents',receipts::text,'paidExpenseCents',expenses::text,'expectedEscrowCents',expected::text,'actualEscrowCents',actual::text,'reconciliationStatus',CASE WHEN l.status='completed' THEN 'post_settlement_not_supported' WHEN actual=expected THEN 'matched' ELSE 'mismatch' END,'shipments',items,'preconditionsSatisfied',cardinality(blockers)=0,'blockers',to_jsonb(blockers),'settlementAuthorized',false);
END $$;
CREATE OR REPLACE FUNCTION public.investor_listing_progress(p_actor uuid,p_listing uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE v_id uuid; p_id uuid; result jsonb;
BEGIN
 SELECT p.id INTO p_id FROM public.parties p JOIN public.users u ON u.id=p.user_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer';
 IF NOT FOUND THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 SELECT l.approved_version_id INTO v_id FROM public.listings l WHERE l.id=p_listing AND (
 EXISTS(SELECT 1 FROM public.contributions c WHERE c.listing_id=l.id AND c.party_id=p_id AND c.source='investor')
 OR (l.status='live' AND EXISTS(SELECT 1 FROM public.parties p JOIN public.party_roles r ON r.party_id=p.id WHERE p.id=p_id AND p.status='active' AND p.kyc_status='approved' AND r.role_code='investor' AND r.status='active' AND NOT EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('investment_block','account_suspension') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL) AND NOT EXISTS(SELECT 1 FROM public.country_restrictions x WHERE x.country_id=p.residence_country_id AND x.restriction_type IN ('investment','all') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.revoked_at IS NULL))));
 IF v_id IS NULL THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT jsonb_build_object('listingId',p_listing,'expectedCostCents',v.funding_target_cents::text,'expectedSaleCents',v.expected_sale_cents::text,'paidExpenseCents',f.paid_expense_cents::text,'receivedSaleCents',f.received_sale_cents::text,'stage',coalesce(lp.derived_stage,0),'shipments',coalesce((SELECT jsonb_agg(jsonb_build_object('number',sh.shipment_number,'name',sh.name,'plannedStartDays',sh.planned_start_days,'collection',public.sale_collection_projection(sh.id),'stage',coalesce(sp.derived_stage,0),'milestones',coalesce((SELECT jsonb_agg(jsonb_build_object('stage',st.stage_no,'recordedAt',h.created_at) ORDER BY st.stage_no) FROM public.shipment_stage_history h JOIN public.shipment_stages st ON st.id=h.stage_id WHERE h.shipment_id=sh.id),'[]'::jsonb)) ORDER BY sh.shipment_number) FROM public.shipments sh LEFT JOIN public.shipment_progress sp ON sp.shipment_id=sh.id WHERE sh.listing_version_id=v.id),'[]'::jsonb)) INTO result FROM public.listing_versions v JOIN public.listing_trade_finance_summary f ON f.listing_version_id=v.id LEFT JOIN public.listing_progress lp ON lp.listing_version_id=v.id WHERE v.id=v_id;
 RETURN result;
END $$;

REVOKE ALL ON FUNCTION public.sale_return(uuid,uuid,integer,text),public.sale_resubmit(uuid,uuid,integer,text,date,bigint,uuid),public.sale_collection_projection(uuid),public.sale_listing_reconciliation(uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.sale_return(uuid,uuid,integer,text),public.sale_resubmit(uuid,uuid,integer,text,date,bigint,uuid),public.sale_listing_reconciliation(uuid,uuid) TO shehnat_api_trade;


-- Common identity namespace for confirmed incoming cash. Future gateway adapters must
-- use the same canonical account namespace, rather than inventing a parallel reference.
CREATE TABLE public.external_incoming_payment_claims(
 account_namespace text NOT NULL CHECK(length(btrim(account_namespace)) BETWEEN 1 AND 200),
 normalized_reference text NOT NULL CHECK(length(btrim(normalized_reference)) BETWEEN 1 AND 200),
 source_kind text NOT NULL CHECK(source_kind IN ('shipment_receipt','wallet_topup')),
 source_id uuid NOT NULL,
 journal_id uuid NOT NULL UNIQUE REFERENCES public.ledger_transactions(id),
 PRIMARY KEY(account_namespace,normalized_reference),
 UNIQUE(source_kind,source_id)
);
ALTER TABLE public.external_incoming_payment_claims ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.external_incoming_payment_claims FROM PUBLIC;
CREATE TRIGGER immutable_incoming_payment_claim BEFORE UPDATE OR DELETE ON public.external_incoming_payment_claims FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE FUNCTION public.claim_sale_incoming_payment() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $claims$
DECLARE j uuid;
BEGIN
 SELECT ledger_transaction_id INTO STRICT j FROM public.shipment_sale_receipts WHERE id=NEW.receipt_id;
 INSERT INTO public.external_incoming_payment_claims VALUES(NEW.receiving_account_ref,lower(btrim(NEW.external_reference)),'shipment_receipt',NEW.receipt_id,j);
 RETURN NEW;
END $claims$;
CREATE TRIGGER claim_sale_incoming_payment AFTER INSERT ON public.sale_external_payment_registry FOR EACH ROW EXECUTE FUNCTION public.claim_sale_incoming_payment();
-- Wallet credits remain blocked by the existing payment gate. This trigger
-- also protects the future adapter when it is intentionally implemented.
-- Future wallet provider adapters must supply the verified common bank identity.
-- Provider-local transaction IDs alone are not comparable with a bank reference.
ALTER TABLE public.payment_transactions
 ADD COLUMN receiving_account_ref text REFERENCES public.sale_receiving_accounts(account_ref),
 ADD COLUMN verified_external_reference text;
CREATE FUNCTION public.claim_wallet_incoming_payment() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $claims$
BEGIN
 IF TG_OP='UPDATE' AND OLD.status='credited' THEN
 IF NEW.provider_code IS DISTINCT FROM OLD.provider_code OR NEW.provider_transaction_ref IS DISTINCT FROM OLD.provider_transaction_ref OR NEW.receiving_account_ref IS DISTINCT FROM OLD.receiving_account_ref OR NEW.verified_external_reference IS DISTINCT FROM OLD.verified_external_reference OR NEW.ledger_transaction_id IS DISTINCT FROM OLD.ledger_transaction_id OR NEW.status IS DISTINCT FROM OLD.status THEN RAISE EXCEPTION 'credited payment identity immutable'; END IF;
 RETURN NEW;
 END IF;
 IF NEW.status='credited' THEN
 IF NEW.receiving_account_ref IS NULL OR length(btrim(coalesce(NEW.verified_external_reference,''))) NOT BETWEEN 1 AND 200 OR NOT EXISTS(SELECT 1 FROM public.sale_receiving_accounts WHERE account_ref=NEW.receiving_account_ref AND is_active) THEN
 RAISE EXCEPTION 'verified common incoming payment identity required' USING ERRCODE='23514';
 END IF;
 INSERT INTO public.external_incoming_payment_claims VALUES(NEW.receiving_account_ref,lower(btrim(NEW.verified_external_reference)),'wallet_topup',NEW.id,NEW.ledger_transaction_id);
 END IF;
 RETURN NEW;
END $claims$;
CREATE TRIGGER claim_wallet_incoming_payment AFTER INSERT OR UPDATE ON public.payment_transactions FOR EACH ROW EXECUTE FUNCTION public.claim_wallet_incoming_payment();
REVOKE ALL ON FUNCTION public.claim_sale_incoming_payment(),public.claim_wallet_incoming_payment() FROM PUBLIC;


CREATE FUNCTION public.sale_shortfall_list(p_actor uuid,p_sale uuid,p_offset integer) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $sf$
DECLARE sh uuid; items jsonb; finance boolean;
BEGIN
 SELECT shipment_id INTO sh FROM public.shipment_sales WHERE id=p_sale;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 PERFORM public.sale_actor(p_actor,sh);
 IF p_offset IS NULL OR p_offset NOT BETWEEN 0 AND 100000 THEN RAISE EXCEPTION 'invalid offset' USING ERRCODE='22023'; END IF;
 finance:=public.treasury_staff(p_actor);
 SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY x.created_at DESC,x.id DESC),'[]'::jsonb) INTO items FROM
 (SELECT q.id,q.status,q.amount_cents::text,q.receipt_snapshot_cents::text,q.sale_version,q.created_at,q.decided_at,CASE WHEN finance OR q.requested_by=p_actor THEN q.reason END reason,CASE WHEN finance OR q.requested_by=p_actor THEN q.evidence_version_id END evidence_version_id FROM public.shipment_sale_shortfalls q WHERE q.sale_id=p_sale AND (finance OR q.requested_by=p_actor OR q.status='approved') ORDER BY q.created_at DESC,q.id DESC OFFSET p_offset LIMIT 101) x;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(items)>100 THEN items-100 ELSE items END,'hasMore',jsonb_array_length(items)>100);
END $sf$;
REVOKE ALL ON FUNCTION public.sale_shortfall_list(uuid,uuid,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.sale_shortfall_list(uuid,uuid,integer) TO shehnat_api_trade;
-- Only independently approved receiving account identifiers are eligible.
-- Actual account provisioning remains an audited operator/release procedure.
CREATE FUNCTION public.sale_receiving_account_list(p_actor uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $accounts$
DECLARE items jsonb;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 SELECT coalesce(jsonb_agg(jsonb_build_object('accountRef',account_ref) ORDER BY account_ref),'[]'::jsonb) INTO items FROM public.sale_receiving_accounts WHERE is_active;
 RETURN jsonb_build_object('items',items);
END $accounts$;
REVOKE ALL ON FUNCTION public.sale_receiving_account_list(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.sale_receiving_account_list(uuid) TO shehnat_api_trade;


CREATE FUNCTION public.sale_shipment_reconciliation(p_actor uuid,p_shipment uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $recon$
DECLARE lid uuid; summary jsonb; item jsonb;
BEGIN
 SELECT v.listing_id INTO lid FROM public.shipments sh JOIN public.listing_versions v ON v.id=sh.listing_version_id JOIN public.listings l ON l.id=v.listing_id AND l.approved_version_id=v.id WHERE sh.id=p_shipment;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 summary:=public.sale_listing_reconciliation(p_actor,lid);
 SELECT x INTO item FROM jsonb_array_elements(summary->'shipments') x WHERE x->>'shipmentId'=p_shipment::text;
 RETURN (summary-'shipments')||jsonb_build_object('shipment',item,'paidShipmentExpenseCents',(SELECT paid_expense_cents::text FROM public.shipment_finance_summary WHERE shipment_id=p_shipment),'receivedShipmentSaleCents',(SELECT received_sale_cents::text FROM public.shipment_finance_summary WHERE shipment_id=p_shipment));
END $recon$;
REVOKE ALL ON FUNCTION public.sale_shipment_reconciliation(uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.sale_shipment_reconciliation(uuid,uuid) TO shehnat_api_trade;


-- Overpayment observations are retained without posting unallocated money.
-- The underlying receipt remains pending; the immutable record survives retries.
CREATE TABLE public.sale_payment_exceptions(
 request_id uuid PRIMARY KEY REFERENCES public.shipment_receipt_requests(id),
 sale_id uuid NOT NULL REFERENCES public.shipment_sales(id),
 observed_amount_cents bigint NOT NULL CHECK(observed_amount_cents>0),
 remaining_cents bigint NOT NULL CHECK(remaining_cents>=0),
 excess_cents bigint GENERATED ALWAYS AS (observed_amount_cents-remaining_cents) STORED,
 detected_by uuid NOT NULL REFERENCES public.users(id),
 detected_at timestamptz NOT NULL DEFAULT now(),
 detection_phase text NOT NULL CHECK(detection_phase IN ('submission','verification')),
 CHECK(observed_amount_cents>remaining_cents)
);
ALTER TABLE public.sale_payment_exceptions ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.sale_payment_exceptions FROM PUBLIC;
CREATE TRIGGER immutable_sale_payment_exception BEFORE UPDATE OR DELETE ON public.sale_payment_exceptions FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE TABLE public.sale_payment_exception_verifications(
 request_id uuid PRIMARY KEY REFERENCES public.sale_payment_exceptions(request_id),
 verified_by uuid NOT NULL REFERENCES public.users(id),
 verified_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.sale_payment_exception_verifications ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.sale_payment_exception_verifications FROM PUBLIC;
CREATE TRIGGER immutable_sale_exception_verification BEFORE UPDATE OR DELETE ON public.sale_payment_exception_verifications FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE FUNCTION public.sale_record_overpayment(p_request uuid,p_actor uuid,p_remaining bigint,p_phase text) RETURNS jsonb LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $exception$
DECLARE q public.shipment_receipt_requests%ROWTYPE;
BEGIN
 SELECT * INTO STRICT q FROM public.shipment_receipt_requests WHERE id=p_request;
 INSERT INTO public.sale_payment_exceptions(request_id,sale_id,observed_amount_cents,remaining_cents,detected_by,detection_phase)
 VALUES(q.id,q.sale_id,q.amount_cents,p_remaining,p_actor,p_phase) ON CONFLICT(request_id) DO NOTHING;
 IF FOUND THEN
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','receipt.overpayment_exception','shipment_receipt_request',q.id,jsonb_build_object('remainingCents',p_remaining::text,'observedCents',q.amount_cents::text,'phase',p_phase));
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,payload) VALUES('sale.receipt_exception','shipment_sale',q.sale_id,'sale-receipt-exception:'||q.id,jsonb_build_object('requestId',q.id,'exceptionType','overpayment'));
 END IF;
 IF p_phase='verification' THEN
 INSERT INTO public.sale_payment_exception_verifications(request_id,verified_by) VALUES(q.id,p_actor) ON CONFLICT(request_id) DO NOTHING;
 IF FOUND THEN INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','receipt.overpayment_verified','shipment_receipt_request',q.id); END IF;
 END IF;
 RETURN jsonb_build_object('id',q.id,'status','reconciliation_required','version',q.version,'exceptionType','overpayment','replayed',false);
END $exception$;
REVOKE ALL ON FUNCTION public.sale_record_overpayment(uuid,uuid,bigint,text) FROM PUBLIC;
CREATE FUNCTION public.sale_payment_exception_list(p_actor uuid,p_sale uuid,p_offset integer) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $exception$
DECLARE items jsonb;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF NOT EXISTS(SELECT 1 FROM public.shipment_sales WHERE id=p_sale) THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF p_offset IS NULL OR p_offset NOT BETWEEN 0 AND 100000 THEN RAISE EXCEPTION 'invalid offset' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY x.detected_at DESC,x.request_id DESC),'[]'::jsonb) INTO items FROM
 (SELECT e.request_id,e.observed_amount_cents::text,e.remaining_cents::text,e.excess_cents::text,e.detected_at,e.detection_phase,EXISTS(SELECT 1 FROM public.sale_payment_exception_verifications v WHERE v.request_id=e.request_id) independently_verified,q.status AS request_status,q.external_reference,q.receiving_account_ref,q.evidence_version_id,q.reason AS decision_reason,CASE WHEN q.status='rejected' THEN 'rejected_observation' ELSE 'open' END reconciliation_status FROM public.sale_payment_exceptions e JOIN public.shipment_receipt_requests q ON q.id=e.request_id WHERE e.sale_id=p_sale ORDER BY e.detected_at DESC,e.request_id DESC OFFSET p_offset LIMIT 101) x;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(items)>100 THEN items-100 ELSE items END,'hasMore',jsonb_array_length(items)>100);
END $exception$;
REVOKE ALL ON FUNCTION public.sale_payment_exception_list(uuid,uuid,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.sale_payment_exception_list(uuid,uuid,integer) TO shehnat_api_trade;

COMMIT;
