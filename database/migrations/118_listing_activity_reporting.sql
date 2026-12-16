BEGIN;
-- Provisional 082. Creation-date filter with current (not historical) listing status.
CREATE FUNCTION public.listing_activity_report(p_actor uuid,p_own boolean,p_from date,p_until date,p_status text,p_after uuid,p_limit integer)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pid uuid; items jsonb; next_id uuid;
BEGIN
 IF p_own IS NULL OR p_from IS NULL OR p_until IS NULL OR NOT isfinite(p_from) OR NOT isfinite(p_until) OR p_until<=p_from OR p_until-p_from>366 OR p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 OR (p_status IS NOT NULL AND p_status NOT IN ('draft','in_review','returned','rejected','awaiting_terms','approved','live','withdrawn','cancelled','completed')) THEN RAISE EXCEPTION 'invalid report filters' USING ERRCODE='22023'; END IF;
 IF p_own THEN
  SELECT p.id INTO pid FROM public.parties p JOIN public.users u ON u.id=p.user_id JOIN public.party_roles r ON r.party_id=p.id AND r.role_code='manager' AND r.status='active' JOIN public.manager_profiles m ON m.party_id=p.id
  WHERE u.id=p_actor AND u.account_type='customer' AND u.status='active' AND p.status='active' AND p.kyc_status='approved'
  AND NOT EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('listing_block','account_suspension') AND x.released_at IS NULL AND x.effective_from<=statement_timestamp() AND (x.effective_to IS NULL OR x.effective_to>statement_timestamp()));
  IF pid IS NULL THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 ELSE
  IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles r ON r.id=ur.role_id AND r.is_active WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND r.code='owner') THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 END IF;
 SELECT coalesce(jsonb_agg(jsonb_build_object('id',q.id,'status',q.status,'createdAt',q.created_at,'approvedVersionId',q.approved_version_id) ORDER BY q.id),'[]'::jsonb) INTO items
 FROM (SELECT l.id,l.status,l.created_at,l.approved_version_id FROM public.listings l WHERE (NOT p_own OR l.manager_party_id=pid)
 AND l.created_at>=p_from::timestamp AT TIME ZONE 'UTC' AND l.created_at<p_until::timestamp AT TIME ZONE 'UTC'
 AND (p_status IS NULL OR l.status=p_status) AND (p_after IS NULL OR l.id>p_after)
 ORDER BY l.id LIMIT p_limit+1) q;
 IF jsonb_array_length(items)>p_limit THEN items:=items-p_limit;next_id:=(items->(p_limit-1)->>'id')::uuid; END IF;
 RETURN jsonb_build_object('items',items,'nextCursor',next_id,'asOf',statement_timestamp(),'statusBasis','current','dateBasis','created_at_utc');
END $$;
REVOKE ALL ON FUNCTION public.listing_activity_report(uuid,boolean,date,date,text,uuid,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.listing_activity_report(uuid,boolean,date,date,text,uuid,integer) TO shehnat_api_trade;
COMMIT;
