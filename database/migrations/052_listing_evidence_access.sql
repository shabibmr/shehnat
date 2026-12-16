BEGIN;
CREATE OR REPLACE FUNCTION public.trade_read_review(p_actor uuid,p_request uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE ar public.approval_requests%ROWTYPE; lv public.listing_versions%ROWTYPE; l public.listings%ROWTYPE; s public.approval_workflow_steps%ROWTYPE; assessments jsonb; docs jsonb;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND pm.code='listing.review') THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 SELECT * INTO ar FROM public.approval_requests WHERE id=p_request AND subject_type='listing_review' FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO STRICT s FROM public.approval_workflow_steps WHERE id=ar.current_step_id;
 IF ar.status<>'pending' OR NOT public.common_can_review(p_actor,s.id) OR (ar.assigned_to IS DISTINCT FROM p_actor AND NOT(public.common_is_owner(p_actor) AND s.allow_owner_override)) THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 SELECT v.* INTO STRICT lv FROM public.approval_subjects sub JOIN public.listing_versions v ON v.id=sub.listing_version_id WHERE sub.id=ar.subject_id;
 SELECT * INTO STRICT l FROM public.listings WHERE id=lv.listing_id FOR SHARE;
 IF l.status<>'in_review' OR l.current_revision<>lv.revision THEN RAISE EXCEPTION 'stale_review' USING ERRCODE='40001'; END IF;
 SELECT coalesce(jsonb_agg(jsonb_build_object('id',m.id,'market_price_cents',m.market_price_cents::text,'assessment',m.assessment,'outcome',m.outcome,'assessed_by',m.assessed_by,'created_at',m.created_at) ORDER BY m.created_at DESC,m.id DESC),'[]'::jsonb) INTO assessments FROM public.listing_market_assessments m WHERE m.listing_version_id=lv.id;
 SELECT coalesce(jsonb_agg(jsonb_build_object('id',v.id,'mime_type',v.mime_type,'size_bytes',v.size_bytes::text,'purpose',dl.purpose) ORDER BY v.id),'[]'::jsonb) INTO docs FROM public.document_links dl JOIN public.document_versions v ON v.id=dl.document_version_id JOIN public.documents d ON d.id=v.document_id WHERE dl.listing_version_id=lv.id AND dl.purpose='listing_evidence' AND d.owner_party_id=l.manager_party_id AND d.document_type='listing_evidence' AND d.status='active' AND v.scan_status='clean' AND v.mime_type IN ('application/pdf','image/jpeg','image/png');
 RETURN jsonb_build_object('documents',docs,'id',ar.id,'listingId',l.id,'revision',lv.revision,'version',ar.version,'assessments',assessments);
END $$;
CREATE FUNCTION public.trade_listing_evidence_download(p_actor uuid,p_request uuid,p_document uuid,p_trace text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $evidence$
DECLARE ar public.approval_requests%ROWTYPE; lv public.listing_versions%ROWTYPE; l public.listings%ROWTYPE; dv public.document_versions%ROWTYPE;
BEGIN
 IF p_document IS NULL OR p_trace IS NULL OR length(p_trace) NOT BETWEEN 1 AND 200 THEN RAISE EXCEPTION 'invalid_download' USING ERRCODE='22023'; END IF;
 -- Reuse current-review authorization and hold share locks until the download audit commits.
 PERFORM public.trade_read_review(p_actor,p_request);
 SELECT * INTO STRICT ar FROM public.approval_requests WHERE id=p_request;
 SELECT v.* INTO STRICT lv FROM public.approval_subjects sub JOIN public.listing_versions v ON v.id=sub.listing_version_id WHERE sub.id=ar.subject_id;
 SELECT * INTO STRICT l FROM public.listings WHERE id=lv.listing_id;
 SELECT v.* INTO dv FROM public.document_links dl JOIN public.document_versions v ON v.id=dl.document_version_id JOIN public.documents d ON d.id=v.document_id
 WHERE dl.listing_version_id=lv.id AND dl.purpose='listing_evidence' AND v.id=p_document AND d.owner_party_id=l.manager_party_id AND d.document_type='listing_evidence' AND d.status='active' AND v.scan_status='clean' AND v.mime_type IN ('application/pdf','image/jpeg','image/png') LIMIT 1 FOR SHARE OF d,v;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 INSERT INTO public.document_access_logs(document_version_id,actor_id,action,request_id) VALUES(dv.id,p_actor,'download',p_trace);
 RETURN jsonb_build_object('storage_key',dv.storage_key,'encryption_key_id',dv.encryption_key_id,'sha256',dv.sha256,'mime_type',dv.mime_type,'size_bytes',dv.size_bytes::text);
END $evidence$;
REVOKE ALL ON FUNCTION public.trade_listing_evidence_download(uuid,uuid,uuid,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.trade_listing_evidence_download(uuid,uuid,uuid,text) TO shehnat_api_trade;
COMMIT;
