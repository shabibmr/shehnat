BEGIN;
-- Provisional Group 08 reservation 149. Step-scoped proof is deliberately
-- distinct from KYC, expense, sale and amendment document purposes.
CREATE TABLE public.shipment_step_evidence_uploads(
 document_version_id uuid PRIMARY KEY REFERENCES public.document_versions(id),
 step_id uuid NOT NULL,
 document_type text NOT NULL,
 uploaded_by uuid NOT NULL REFERENCES public.users(id),
 request_key uuid NOT NULL,
 plan_revision integer NOT NULL CHECK(plan_revision>=0),
 execution_version integer NOT NULL CHECK(execution_version>0),
 created_at timestamptz NOT NULL DEFAULT now(),
 FOREIGN KEY(step_id,document_type) REFERENCES public.shipment_step_requirements(step_id,document_type),
 UNIQUE(uploaded_by,request_key)
);
CREATE INDEX ix_step_evidence_uploads_scope ON public.shipment_step_evidence_uploads(step_id,document_version_id);
ALTER TABLE public.shipment_step_evidence_uploads ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.shipment_step_evidence_uploads FROM PUBLIC,shehnat_api_trade;
CREATE TRIGGER immutable_step_evidence_upload BEFORE UPDATE OR DELETE ON public.shipment_step_evidence_uploads
 FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();

-- No customer or finance/reviewer-only directory access. Reuse shipment_actor
-- and the authoritative effective Step and takeover rules.
CREATE FUNCTION public.ops_step_context(p_actor uuid,p_shipment uuid,p_step uuid,p_plan integer,p_run integer,p_mode text)
RETURNS TABLE(manager_party_id uuid,owner_kind text,owner_user_id uuid)
LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp AS $context$
DECLARE l public.listings%ROWTYPE; st public.shipment_effective_steps%ROWTYPE; current_run integer;
BEGIN
 IF public.shipment_actor(p_actor,NULL::uuid) IS DISTINCT FROM 'operations' THEN RAISE EXCEPTION 'operations required' USING ERRCODE='42501'; END IF;
 IF p_shipment IS NULL OR p_step IS NULL OR p_plan IS NULL OR p_plan<0 OR p_run IS NULL OR p_run<0 OR p_mode IS NULL OR p_mode NOT IN ('assignee','evidence') THEN RAISE EXCEPTION 'invalid Step scope' USING ERRCODE='22023'; END IF;
 SELECT ls.* INTO l FROM public.listings ls JOIN public.shipments sh ON sh.listing_version_id=ls.approved_version_id WHERE sh.id=p_shipment;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF l.status<>'live' OR public.shipment_written_off(p_shipment) OR EXISTS(SELECT 1 FROM public.listing_cancellations c WHERE c.listing_id=l.id AND c.status IN ('proposed','approved','executed')) OR EXISTS(SELECT 1 FROM public.settlements s WHERE s.listing_id=l.id) THEN RAISE EXCEPTION 'shipment unavailable' USING ERRCODE='40001'; END IF;
 SELECT s.* INTO st FROM public.shipment_effective_steps s WHERE s.id=p_step AND s.shipment_id=p_shipment;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT coalesce((SELECT er.version FROM public.shipment_execution_runs er WHERE er.shipment_id=p_shipment),0) INTO current_run;
 IF p_plan<>public.shipment_plan_revision(p_shipment) OR p_run<>current_run THEN RAISE EXCEPTION 'stale Step scope' USING ERRCODE='40001'; END IF;
 IF p_mode='assignee' THEN
  IF st.status<>'pending' OR EXISTS(SELECT 1 FROM public.shipment_expenses e WHERE e.step_id=st.id) OR EXISTS(SELECT 1 FROM public.shipment_execution_evidence e WHERE e.step_id=st.id) THEN RAISE EXCEPTION 'Step already executed or financially committed' USING ERRCODE='40001'; END IF;
 ELSE
  IF st.status<>'in_progress' OR current_run=0 THEN RAISE EXCEPTION 'Step is not in progress' USING ERRCODE='40001'; END IF;
  IF NOT ((st.effective_owner_kind='operations' AND (st.effective_owner_user_id IS NULL OR st.effective_owner_user_id=p_actor)) OR (st.effective_owner_kind='manager' AND public.shipment_manager_takeover(p_shipment))) THEN RAISE EXCEPTION 'step owner required' USING ERRCODE='42501'; END IF;
 END IF;
 RETURN QUERY SELECT l.manager_party_id,st.effective_owner_kind::text,st.effective_owner_user_id;
END $context$;

CREATE FUNCTION public.ops_step_assignees(p_actor uuid,p_shipment uuid,p_step uuid,p_plan integer,p_run integer,p_after uuid,p_limit integer)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $assignees$
DECLARE ctx record; items jsonb;
BEGIN
 SELECT * INTO STRICT ctx FROM public.ops_step_context(p_actor,p_shipment,p_step,p_plan,p_run,'assignee');
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'invalid page size' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(jsonb_build_object('id',q.id,'displayName',q.label) ORDER BY q.id),'[]'::jsonb) INTO items
 FROM (SELECT u.id,CASE WHEN ctx.owner_kind='operations' THEN u.staff_display_name ELSE p.display_name END AS label
  FROM public.users u LEFT JOIN public.parties p ON p.user_id=u.id AND p.id=ctx.manager_party_id
  WHERE (p_after IS NULL OR u.id>p_after)
   AND ((ctx.owner_kind='operations' AND u.account_type='staff') OR (ctx.owner_kind='manager' AND p.id IS NOT NULL))
   AND public.amendment_assignee_valid(p_shipment,ctx.owner_kind,u.id)
  ORDER BY u.id LIMIT p_limit+1) q;
 RETURN jsonb_build_object('shipmentId',p_shipment,'stepId',p_step,'planRevision',p_plan,'executionVersion',p_run,'ownerKind',ctx.owner_kind,
  'currentAssignee',ctx.owner_user_id,'canClear',ctx.owner_user_id IS NOT NULL,
  'items',CASE WHEN jsonb_array_length(items)>p_limit THEN items-p_limit ELSE items END,'hasMore',jsonb_array_length(items)>p_limit);
END $assignees$;

-- Only scoped clean metadata; no generic manager document search or storage keys.
CREATE FUNCTION public.ops_step_evidence(p_actor uuid,p_shipment uuid,p_step uuid,p_plan integer,p_run integer,p_after uuid,p_limit integer)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $evidence$
DECLARE ctx record; items jsonb; requirements jsonb;
BEGIN
 SELECT * INTO STRICT ctx FROM public.ops_step_context(p_actor,p_shipment,p_step,p_plan,p_run,'evidence');
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'invalid page size' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(jsonb_build_object('documentType',q.document_type,'required',q.required) ORDER BY q.document_type),'[]'::jsonb) INTO requirements
 FROM public.shipment_step_requirements q WHERE q.step_id=p_step;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q."documentVersionId"),'[]'::jsonb) INTO items FROM (
  SELECT e.document_version_id AS "documentVersionId",e.document_type AS "documentType",v.original_filename AS filename,
   v.mime_type AS "mimeType",v.size_bytes::text AS "sizeBytes",e.created_at AS "uploadedAt"
  FROM public.shipment_step_evidence_uploads e JOIN public.document_versions v ON v.id=e.document_version_id JOIN public.documents d ON d.id=v.document_id
  WHERE e.step_id=p_step AND (p_after IS NULL OR e.document_version_id>p_after)
   AND d.owner_party_id=ctx.manager_party_id AND d.document_type='shipment_step_evidence' AND d.status='active' AND v.scan_status='clean'
  ORDER BY e.document_version_id LIMIT p_limit+1) q;
 RETURN jsonb_build_object('shipmentId',p_shipment,'stepId',p_step,'planRevision',p_plan,'executionVersion',p_run,
  'requirements',requirements,'items',CASE WHEN jsonb_array_length(items)>p_limit THEN items-p_limit ELSE items END,'hasMore',jsonb_array_length(items)>p_limit);
END $evidence$;

-- Called only by trusted scanner/storage integration; no financial posting.
CREATE FUNCTION public.ops_step_evidence_upload(p_actor uuid,p_shipment uuid,p_step uuid,p_plan integer,p_run integer,
 p_type text,p_request uuid,p_filename text,p_mime text,p_size bigint,p_hash text,p_storage text,p_key text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $upload$
DECLARE ctx record; prior record; did uuid; vid uuid;
BEGIN
 PERFORM public.ops_step_context(p_actor,p_shipment,p_step,p_plan,p_run,'evidence');
 PERFORM public.amendment_context(p_shipment);
 SELECT * INTO STRICT ctx FROM public.ops_step_context(p_actor,p_shipment,p_step,p_plan,p_run,'evidence');
 IF NOT public.shipment_execution_enabled() THEN RAISE EXCEPTION 'shipment execution disabled' USING ERRCODE='55000'; END IF;
 IF p_type IS NULL OR length(btrim(p_type)) NOT BETWEEN 1 AND 100 OR p_request IS NULL
  OR p_filename IS NULL OR length(btrim(p_filename)) NOT BETWEEN 1 AND 200 OR length(p_filename)>200
  OR strpos(p_filename,'/')>0 OR strpos(p_filename,chr(92))>0 OR p_filename ~ '[[:cntrl:]]'
  OR p_mime IS NULL OR p_mime NOT IN ('application/pdf','image/jpeg','image/png')
  OR p_size IS NULL OR p_size NOT BETWEEN 1 AND 5242880 OR p_hash IS NULL OR p_hash !~ '^[0-9a-f]{64}$'
  OR p_storage IS NULL OR p_storage !~ '^[0-9a-f]{64}$' OR p_key IS NULL OR length(btrim(p_key)) NOT BETWEEN 1 AND 200
 THEN RAISE EXCEPTION 'invalid evidence metadata' USING ERRCODE='22023'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.shipment_step_requirements q WHERE q.step_id=p_step AND q.document_type=p_type) THEN RAISE EXCEPTION 'document type is not a current Step requirement' USING ERRCODE='23514'; END IF;
 SELECT e.*,v.original_filename,v.mime_type,v.size_bytes,v.sha256,v.scan_status,d.status AS document_status,d.owner_party_id,d.document_type AS internal_type INTO prior
 FROM public.shipment_step_evidence_uploads e JOIN public.document_versions v ON v.id=e.document_version_id JOIN public.documents d ON d.id=v.document_id
 WHERE e.uploaded_by=p_actor AND e.request_key=p_request;
 IF FOUND THEN
  IF prior.step_id<>p_step OR prior.document_type<>p_type OR prior.plan_revision<>p_plan OR prior.execution_version<>p_run
   OR prior.original_filename<>p_filename OR prior.mime_type<>p_mime OR prior.size_bytes<>p_size OR prior.sha256::text<>p_hash
  THEN RAISE EXCEPTION 'Step evidence idempotency conflict' USING ERRCODE='40001'; END IF;
  IF prior.scan_status<>'clean' OR prior.document_status<>'active' OR prior.owner_party_id<>ctx.manager_party_id OR prior.internal_type<>'shipment_step_evidence' THEN RAISE EXCEPTION 'clean Step evidence unavailable' USING ERRCODE='23514'; END IF;
  RETURN jsonb_build_object('shipmentId',p_shipment,'stepId',p_step,'documentType',p_type,'documentVersionId',prior.document_version_id,'scanStatus','clean','replayed',true);
 END IF;
 INSERT INTO public.documents(owner_party_id,document_type,created_by) VALUES(ctx.manager_party_id,'shipment_step_evidence',p_actor) RETURNING id INTO did;
 INSERT INTO public.document_versions(document_id,revision,original_filename,mime_type,size_bytes,sha256,storage_key,encryption_key_id,scan_status,uploaded_by)
 VALUES(did,1,p_filename,p_mime,p_size,p_hash,p_storage,p_key,'clean',p_actor) RETURNING id INTO vid;
 INSERT INTO public.shipment_step_evidence_uploads(document_version_id,step_id,document_type,uploaded_by,request_key,plan_revision,execution_version)
 VALUES(vid,p_step,p_type,p_actor,p_request,p_plan,p_run);
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
 VALUES(p_actor,'user','shipment.step_evidence_upload','document_version',vid,jsonb_build_object('shipmentId',p_shipment,'stepId',p_step,'documentType',p_type,'planRevision',p_plan,'executionVersion',p_run));
 RETURN jsonb_build_object('shipmentId',p_shipment,'stepId',p_step,'documentType',p_type,'documentVersionId',vid,'scanStatus','clean','replayed',false);
END $upload$;

-- Current 065 command, with only the completion evidence type predicate changed.
CREATE OR REPLACE FUNCTION public.shipment_execute(p_actor uuid,p_shipment uuid,p_step uuid,p_version integer,p_action text,p_evidence jsonb) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE l public.listings%ROWTYPE; sh public.shipments%ROWTYPE; st public.shipment_steps%ROWTYPE; run public.shipment_execution_runs%ROWTYPE; who text; doc record; stage integer; target numeric;
BEGIN
 IF p_action IS NULL OR p_action NOT IN ('activate','start','complete','verify') OR p_version IS NULL OR p_version<0 OR jsonb_typeof(p_evidence) IS DISTINCT FROM 'array' OR jsonb_array_length(p_evidence)>30 OR (p_action<>'complete' AND jsonb_array_length(p_evidence)>0) THEN RAISE EXCEPTION 'invalid execution command' USING ERRCODE='22023'; END IF;
 SELECT * INTO sh FROM public.shipments WHERE id=p_shipment;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT ls.* INTO l FROM public.listings ls JOIN public.listing_versions v ON v.listing_id=ls.id WHERE v.id=sh.listing_version_id FOR UPDATE OF ls;
 who:=public.shipment_actor(p_actor,l.manager_party_id);
 IF who='manager' AND public.shipment_manager_takeover(sh.id) THEN RAISE EXCEPTION 'operations takeover required' USING ERRCODE='42501'; END IF;
 IF NOT public.shipment_execution_enabled() THEN RAISE EXCEPTION 'shipment execution disabled' USING ERRCODE='55000'; END IF;
 IF l.status<>'live' OR public.shipment_written_off(sh.id) OR l.approved_version_id IS DISTINCT FROM sh.listing_version_id OR EXISTS(SELECT 1 FROM public.listing_cancellations WHERE listing_id=l.id AND status IN ('proposed','approved','executed')) THEN RAISE EXCEPTION 'listing execution unavailable'; END IF;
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
 IF NOT FOUND OR NOT EXISTS(SELECT 1 FROM public.shipment_effective_steps WHERE id=p_step) THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF p_action IN ('start','complete') AND NOT (who='operations' AND public.shipment_manager_takeover(sh.id) AND EXISTS(SELECT 1 FROM public.shipment_effective_steps WHERE id=st.id AND effective_owner_kind='manager')) AND ((SELECT effective_owner_kind FROM public.shipment_effective_steps WHERE id=st.id)<>who OR (EXISTS(SELECT 1 FROM public.shipment_effective_steps WHERE id=st.id AND effective_owner_user_id IS NOT NULL AND effective_owner_user_id<>p_actor))) THEN RAISE EXCEPTION 'step owner required' USING ERRCODE='42501'; END IF;
 IF p_action='start' AND st.status='pending' THEN
 IF EXISTS(SELECT 1 FROM public.shipment_effective_steps x WHERE x.shipment_id=sh.id AND x.effective_sequence_no<(SELECT effective_sequence_no FROM public.shipment_effective_steps WHERE id=st.id) AND NOT(x.status IN ('verified','skipped') OR (x.status='done' AND NOT x.verification_required))) THEN RAISE EXCEPTION 'prior steps incomplete'; END IF;
 UPDATE public.shipment_steps SET status='in_progress' WHERE id=st.id;
 ELSIF p_action='complete' AND st.status='in_progress' THEN
 FOR doc IN SELECT * FROM jsonb_to_recordset(p_evidence) AS x("documentType" text,"documentVersionId" uuid) LOOP
 IF NOT EXISTS(SELECT 1 FROM public.shipment_step_requirements q JOIN public.document_versions dv ON dv.id=doc."documentVersionId" JOIN public.documents d ON d.id=dv.document_id WHERE q.step_id=st.id AND q.document_type=doc."documentType" AND d.owner_party_id=l.manager_party_id AND d.status='active' AND dv.scan_status='clean' AND ((d.document_type=q.document_type AND d.document_type<>'shipment_step_evidence') OR (d.document_type='shipment_step_evidence' AND EXISTS(SELECT 1 FROM public.shipment_step_evidence_uploads e WHERE e.document_version_id=dv.id AND e.step_id=st.id AND e.document_type=q.document_type)))) THEN RAISE EXCEPTION 'invalid shipment evidence'; END IF;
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
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','shipment.'||p_action,'shipment',sh.id,jsonb_build_object('stepId',p_step,'version',run.version,'stage',stage,'operationsTakeover',who='operations' AND public.shipment_manager_takeover(sh.id)));
 RETURN jsonb_build_object('shipmentId',sh.id,'version',run.version,'derivedStage',stage);
END $$;

REVOKE ALL ON FUNCTION public.ops_step_context(uuid,uuid,uuid,integer,integer,text),
 public.ops_step_assignees(uuid,uuid,uuid,integer,integer,uuid,integer),
 public.ops_step_evidence(uuid,uuid,uuid,integer,integer,uuid,integer),
 public.ops_step_evidence_upload(uuid,uuid,uuid,integer,integer,text,uuid,text,text,bigint,text,text,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.ops_step_assignees(uuid,uuid,uuid,integer,integer,uuid,integer),
 public.ops_step_evidence(uuid,uuid,uuid,integer,integer,uuid,integer),
 public.ops_step_evidence_upload(uuid,uuid,uuid,integer,integer,text,uuid,text,text,bigint,text,text,text) TO shehnat_api_trade;
COMMIT;
