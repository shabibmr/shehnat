BEGIN;
-- Administrative preparation only. Do not alter existing approval/funding gates.
CREATE FUNCTION public.owner_shareholder_read(p_actor uuid,p_offset integer) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE items jsonb;
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner_required' USING ERRCODE='42501'; END IF;
 IF p_offset IS NULL OR p_offset NOT BETWEEN 0 AND 100000 THEN RAISE EXCEPTION 'invalid offset' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.party_id),'[]'::jsonb) INTO items FROM (SELECT r.party_id,p.display_name,r.status,r.version,r.approved_at,r.reason FROM public.party_roles r JOIN public.parties p ON p.id=r.party_id WHERE r.role_code='shareholder' ORDER BY r.party_id OFFSET p_offset LIMIT 101) q;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(items)>100 THEN items-100 ELSE items END,'hasMore',jsonb_array_length(items)>100);
END $$;
CREATE FUNCTION public.owner_shareholder_save(p_actor uuid,p_party uuid,p_version integer,p_status text,p_reason text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE r public.party_roles%ROWTYPE; pt public.parties%ROWTYPE;
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner_required' USING ERRCODE='42501'; END IF;
 IF p_status IS NULL OR p_status NOT IN ('active','suspended') OR p_version IS NULL OR p_version<0 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid shareholder command' USING ERRCODE='22023'; END IF;
 SELECT * INTO pt FROM public.parties WHERE id=p_party FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF p_status='active' AND (pt.status<>'active' OR pt.kyc_status<>'approved' OR NOT EXISTS(SELECT 1 FROM public.users WHERE id=pt.user_id AND status='active' AND account_type='customer')) THEN RAISE EXCEPTION 'shareholder_not_eligible' USING ERRCODE='23514'; END IF;
 SELECT * INTO r FROM public.party_roles WHERE party_id=p_party AND role_code='shareholder' FOR UPDATE;
 IF NOT FOUND THEN
 IF p_version<>0 OR p_status<>'active' THEN RAISE EXCEPTION 'stale_version' USING ERRCODE='40001'; END IF;
 INSERT INTO public.party_roles(party_id,role_code,status,approved_by,approved_at,reason) VALUES(p_party,'shareholder','active',p_actor,now(),btrim(p_reason)) RETURNING * INTO r;
 ELSE
 IF r.version<>p_version OR r.status NOT IN ('active','suspended') OR r.status=p_status THEN RAISE EXCEPTION 'stale_version' USING ERRCODE='40001'; END IF;
 UPDATE public.party_roles SET status=p_status,version=version+1,updated_at=now(),reason=btrim(p_reason),suspended_at=CASE WHEN p_status='suspended' THEN now() ELSE NULL END,approved_by=CASE WHEN p_status='active' THEN p_actor ELSE approved_by END,approved_at=CASE WHEN p_status='active' THEN now() ELSE approved_at END WHERE id=r.id RETURNING * INTO r;
 END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','shareholder.'||p_status,'party_role',r.id,jsonb_build_object('partyId',p_party,'reason',btrim(p_reason),'version',r.version));
 RETURN jsonb_build_object('partyId',p_party,'status',r.status,'version',r.version);
END $$;
-- A draft assessment is deliberately non-mutating: no waiver, treasury reserve
-- or shareholder financial entitlement is created by this function.
CREATE FUNCTION public.staff_waiver_assessment(p_actor uuid,p_listing uuid,p_buyer uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE l public.listings%ROWTYPE; v public.listing_versions%ROWTYPE; eligible boolean;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 SELECT * INTO l FROM public.listings WHERE id=p_listing;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO v FROM public.listing_versions WHERE listing_id=l.id AND revision=l.current_revision;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT EXISTS(SELECT 1 FROM public.listing_parties lp JOIN public.parties p ON p.id=lp.party_id JOIN public.users u ON u.id=p.user_id JOIN public.party_roles r ON r.party_id=p.id WHERE lp.listing_version_id=v.id AND lp.role_code='buyer' AND p.id=p_buyer AND p.status='active' AND p.kyc_status='approved' AND u.status='active' AND r.role_code='shareholder' AND r.status='active' AND NOT EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('account_suspension','listing_block','investment_block','wallet_hold') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL)) INTO eligible;
 RETURN jsonb_build_object('listingId',l.id,'listingVersionId',v.id,'listingStatus',l.status,'buyerPartyId',p_buyer,'eligibleShareholderBuyer',eligible,'draftEligible',eligible AND l.status='draft','managerDepositPct',v.manager_capital_pct::text,'executionEnabled',false,'approvalRequired',true,'financialRulesAndShariaReviewRequired',true);
END $$;
REVOKE ALL ON FUNCTION public.owner_shareholder_read(uuid,integer),public.owner_shareholder_save(uuid,uuid,integer,text,text),public.staff_waiver_assessment(uuid,uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.owner_shareholder_read(uuid,integer),public.owner_shareholder_save(uuid,uuid,integer,text,text) TO shehnat_api_staff_review;
GRANT EXECUTE ON FUNCTION public.staff_waiver_assessment(uuid,uuid,uuid) TO shehnat_api_trade;
COMMIT;
