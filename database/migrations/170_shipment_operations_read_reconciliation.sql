BEGIN;
-- Reserved Group 08 170: read-only reconciliation, no command gate changes.
CREATE FUNCTION public.ops_reconciliation_manager(p_actor uuid,p_shipment uuid) RETURNS uuid
LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp AS $scope$
DECLARE manager uuid;
BEGIN
 IF public.shipment_actor(p_actor,NULL::uuid) IS DISTINCT FROM 'operations' THEN RAISE EXCEPTION 'operations required' USING ERRCODE='42501'; END IF;
 SELECT l.manager_party_id INTO manager FROM public.shipments s JOIN public.listing_versions v ON v.id=s.listing_version_id JOIN public.listings l ON l.id=v.listing_id WHERE s.id=p_shipment AND l.approved_version_id=v.id;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 RETURN manager;
END $scope$;
CREATE FUNCTION public.ops_step_evidence_receipt(p_actor uuid,p_shipment uuid,p_step uuid,p_request uuid,p_plan integer,p_run integer,p_type text,p_filename text,p_mime text,p_size bigint,p_hash text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $receipt$
DECLARE manager uuid; prior record;
BEGIN
 manager:=public.ops_reconciliation_manager(p_actor,p_shipment);
 IF p_step IS NULL OR p_request IS NULL OR p_plan IS NULL OR p_plan<0 OR p_run IS NULL OR p_run<1
 OR p_type IS NULL OR length(btrim(p_type)) NOT BETWEEN 1 AND 100 OR length(p_type)>100
 OR p_filename IS NULL OR length(btrim(p_filename)) NOT BETWEEN 1 AND 200 OR length(p_filename)>200
 OR p_mime IS NULL OR p_mime NOT IN ('application/pdf','image/jpeg','image/png')
 OR p_size IS NULL OR p_size NOT BETWEEN 1 AND 5242880 OR p_hash IS NULL OR p_hash !~ '^[0-9a-f]{64}$'
 THEN RAISE EXCEPTION 'invalid receipt lookup' USING ERRCODE='22023'; END IF;
 SELECT e.*,v.original_filename,v.mime_type,v.size_bytes,v.sha256,v.scan_status,d.status AS document_status
 INTO prior FROM public.shipment_step_evidence_uploads e JOIN public.shipment_steps s ON s.id=e.step_id
 JOIN public.document_versions v ON v.id=e.document_version_id JOIN public.documents d ON d.id=v.document_id
 WHERE e.uploaded_by=p_actor AND e.request_key=p_request AND s.shipment_id=p_shipment AND e.step_id=p_step
 AND d.owner_party_id=manager AND d.document_type='shipment_step_evidence';
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF prior.plan_revision<>p_plan OR prior.execution_version<>p_run OR prior.document_type<>p_type
 OR prior.original_filename<>p_filename OR prior.mime_type<>p_mime OR prior.size_bytes<>p_size OR prior.sha256::text<>p_hash
 THEN RAISE EXCEPTION 'Step evidence receipt conflict' USING ERRCODE='40001'; END IF;
 RETURN jsonb_build_object('shipmentId',p_shipment,'stepId',p_step,'requestKey',p_request,'planRevision',p_plan,'executionVersion',p_run,
 'documentType',p_type,'documentVersionId',prior.document_version_id,'recordedAt',prior.created_at,
 'currentlyClean',prior.document_status='active' AND prior.scan_status='clean',
 'linked',EXISTS(SELECT 1 FROM public.shipment_execution_evidence e WHERE e.step_id=p_step AND e.document_type=p_type AND e.document_version_id=prior.document_version_id));
END $receipt$;
-- Own historical upload metadata only, never a generic document catalogue.
CREATE FUNCTION public.ops_step_evidence_history(p_actor uuid,p_shipment uuid,p_after uuid,p_limit integer)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $history$
DECLARE manager uuid; items jsonb;
BEGIN
 manager:=public.ops_reconciliation_manager(p_actor,p_shipment);
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'invalid page size' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q."documentVersionId"),'[]'::jsonb) INTO items FROM (
 SELECT e.document_version_id AS "documentVersionId",e.step_id AS "stepId",e.document_type AS "documentType",
 e.plan_revision AS "planRevision",e.execution_version AS "executionVersion",v.original_filename AS filename,
 e.created_at AS "recordedAt",(d.status='active' AND v.scan_status='clean') AS "currentlyClean",
 EXISTS(SELECT 1 FROM public.shipment_execution_evidence x WHERE x.step_id=e.step_id AND x.document_type=e.document_type AND x.document_version_id=e.document_version_id) AS linked
 FROM public.shipment_step_evidence_uploads e JOIN public.shipment_steps s ON s.id=e.step_id
 JOIN public.document_versions v ON v.id=e.document_version_id JOIN public.documents d ON d.id=v.document_id
 WHERE e.uploaded_by=p_actor AND s.shipment_id=p_shipment AND d.owner_party_id=manager AND d.document_type='shipment_step_evidence'
 AND (p_after IS NULL OR e.document_version_id>p_after) ORDER BY e.document_version_id LIMIT p_limit+1) q;
 RETURN jsonb_build_object('shipmentId',p_shipment,'items',CASE WHEN jsonb_array_length(items)>p_limit THEN items-p_limit ELSE items END,'hasMore',jsonb_array_length(items)>p_limit);
END $history$;
-- Preserve the existing expense-read authorization and whole-shipment total.
CREATE FUNCTION public.ops_expense_page(p_actor uuid,p_shipment uuid,p_after uuid,p_limit integer)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $page$
DECLARE manager uuid; items jsonb; cursor_at timestamptz;
BEGIN
 SELECT l.manager_party_id INTO manager FROM public.shipments sh JOIN public.listing_versions v ON v.id=sh.listing_version_id JOIN public.listings l ON l.id=v.listing_id
 WHERE sh.id=p_shipment AND l.approved_version_id=v.id;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF NOT public.treasury_staff(p_actor) THEN PERFORM public.shipment_actor(p_actor,manager); ELSE PERFORM public.treasury_require_permission(p_actor); END IF;
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'invalid page size' USING ERRCODE='22023'; END IF;
 IF p_after IS NOT NULL THEN
  SELECT e.created_at INTO cursor_at FROM public.shipment_expenses e WHERE e.id=p_after AND e.shipment_id=p_shipment;
  IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.created_at DESC,q.id DESC),'[]'::jsonb) INTO items FROM (
 SELECT e.id,e.expense_kind,e.description,e.status,e.version,e.planned_amount_cents::text,e.actual_amount_cents::text,
 p.amount_cents::text paid_cents,p.ledger_transaction_id,e.created_at FROM public.shipment_expenses e LEFT JOIN public.expense_payments p ON p.expense_id=e.id
 WHERE e.shipment_id=p_shipment AND (p_after IS NULL OR (e.created_at,e.id)<(cursor_at,p_after)) ORDER BY e.created_at DESC,e.id DESC LIMIT p_limit+1) q;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(items)>p_limit THEN items-p_limit ELSE items END,'hasMore',jsonb_array_length(items)>p_limit,
 'executionEnabled',public.expense_payments_enabled() AND public.internal_funding_enabled(),'paidCents',(SELECT paid_expense_cents::text FROM public.shipment_finance_summary WHERE shipment_id=p_shipment));
END $page$;
REVOKE ALL ON FUNCTION public.ops_reconciliation_manager(uuid,uuid),
 public.ops_step_evidence_receipt(uuid,uuid,uuid,uuid,integer,integer,text,text,text,bigint,text),
 public.ops_step_evidence_history(uuid,uuid,uuid,integer),public.ops_expense_page(uuid,uuid,uuid,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.ops_step_evidence_receipt(uuid,uuid,uuid,uuid,integer,integer,text,text,text,bigint,text),
 public.ops_step_evidence_history(uuid,uuid,uuid,integer),public.ops_expense_page(uuid,uuid,uuid,integer) TO shehnat_api_trade;
COMMIT;
