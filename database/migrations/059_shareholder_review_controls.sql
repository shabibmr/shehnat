BEGIN;
CREATE TABLE public.listing_shareholder_reviews (
 listing_version_id uuid PRIMARY KEY REFERENCES public.listing_versions(id),
 buyer_party_id uuid REFERENCES public.parties(id),
 buyer_recorded_by uuid NOT NULL REFERENCES public.users(id),
 buyer_reason text NOT NULL CHECK(length(btrim(buyer_reason)) BETWEEN 1 AND 1000),
 waiver_requested boolean NOT NULL DEFAULT false,
 waiver_authorized_by uuid REFERENCES public.users(id),
 waiver_reason text,
 version integer NOT NULL DEFAULT 1 CHECK(version>0),
 updated_at timestamptz NOT NULL DEFAULT now(),
 CHECK ((NOT waiver_requested AND waiver_authorized_by IS NULL AND waiver_reason IS NULL) OR
 (waiver_requested AND buyer_party_id IS NOT NULL AND waiver_authorized_by IS NOT NULL AND length(btrim(coalesce(waiver_reason,''))) BETWEEN 1 AND 1000))
);
ALTER TABLE public.listing_shareholder_reviews ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.listing_shareholder_reviews FROM PUBLIC;

CREATE FUNCTION public.shareholder_eligible(p_party uuid) RETURNS boolean LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $eligible$
 SELECT EXISTS(SELECT 1 FROM public.parties p JOIN public.users u ON u.id=p.user_id
 WHERE p.id=p_party AND p.status='active' AND p.kyc_status='approved' AND u.status='active' AND u.account_type='customer'
 AND EXISTS(SELECT 1 FROM public.party_roles r WHERE r.party_id=p.id AND r.role_code IN ('investor','manager') AND r.status='active')
 AND NOT EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('account_suspension','listing_block','investment_block','wallet_hold') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL))
$eligible$;
REVOKE ALL ON FUNCTION public.shareholder_eligible(uuid) FROM PUBLIC;

CREATE FUNCTION public.owner_set_shareholder(p_actor uuid,p_party uuid,p_version integer,p_active boolean,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $role$
DECLARE r public.party_roles%ROWTYPE; before_status text;
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner_required' USING ERRCODE='42501'; END IF;
 IF p_version IS NULL OR p_version<0 OR p_active IS NULL OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid_shareholder' USING ERRCODE='22023'; END IF;
 PERFORM 1 FROM public.parties WHERE id=p_party FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO r FROM public.party_roles WHERE party_id=p_party AND role_code='shareholder' FOR UPDATE;
 IF coalesce(r.version,0)<>p_version THEN RAISE EXCEPTION 'stale_version' USING ERRCODE='40001'; END IF;
 IF p_active AND NOT public.shareholder_eligible(p_party) THEN RAISE EXCEPTION 'shareholder_not_eligible' USING ERRCODE='23514'; END IF;
 IF (p_active AND r.status='active') OR (NOT p_active AND r.status IS DISTINCT FROM 'active') THEN RAISE EXCEPTION 'invalid_shareholder_transition' USING ERRCODE='22023'; END IF;
 before_status:=r.status;
 IF r.id IS NULL THEN
 INSERT INTO public.party_roles(party_id,role_code,status,approved_by,approved_at,reason) VALUES(p_party,'shareholder','active',p_actor,now(),btrim(p_reason)) RETURNING * INTO r;
 ELSE
 UPDATE public.party_roles SET status=CASE WHEN p_active THEN 'active' ELSE 'revoked' END,approved_by=CASE WHEN p_active THEN p_actor ELSE approved_by END,approved_at=CASE WHEN p_active THEN now() ELSE approved_at END,revoked_at=CASE WHEN p_active THEN NULL ELSE now() END,suspended_at=NULL,reason=btrim(p_reason),version=version+1,updated_at=now() WHERE id=r.id RETURNING * INTO r;
 END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user',CASE WHEN p_active THEN 'shareholder.designate' ELSE 'shareholder.revoke' END,'party',p_party,jsonb_build_object('from',before_status,'to',r.status,'version',r.version,'reason',btrim(p_reason)));
 RETURN jsonb_build_object('partyId',p_party,'status',r.status,'version',r.version);
END $role$;
REVOKE ALL ON FUNCTION public.owner_set_shareholder(uuid,uuid,integer,boolean,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.owner_set_shareholder(uuid,uuid,integer,boolean,text) TO shehnat_api_staff_review;

-- Preserve the existing 053 API contract, but use the same eligibility and
-- lifecycle command for activation. Suspension remains distinct from revocation.
CREATE OR REPLACE FUNCTION public.owner_shareholder_save(p_actor uuid,p_party uuid,p_version integer,p_status text,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $compat$
DECLARE r public.party_roles%ROWTYPE;
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner_required' USING ERRCODE='42501'; END IF;
 IF p_status IS NULL OR p_status NOT IN ('active','suspended') OR p_version IS NULL OR p_version<0 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid shareholder command' USING ERRCODE='22023'; END IF;
 PERFORM 1 FROM public.parties WHERE id=p_party FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO r FROM public.party_roles WHERE party_id=p_party AND role_code='shareholder' FOR UPDATE;
 IF coalesce(r.version,0)<>p_version OR (r.id IS NULL AND p_status<>'active') OR (r.id IS NOT NULL AND (r.status NOT IN ('active','suspended') OR r.status=p_status)) THEN RAISE EXCEPTION 'stale_version' USING ERRCODE='40001'; END IF;
 IF p_status='active' THEN RETURN public.owner_set_shareholder(p_actor,p_party,p_version,true,p_reason); END IF;
 UPDATE public.party_roles SET status='suspended',version=version+1,updated_at=now(),reason=btrim(p_reason),suspended_at=now() WHERE id=r.id RETURNING * INTO r;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','shareholder.suspended','party_role',r.id,jsonb_build_object('partyId',p_party,'reason',btrim(p_reason),'version',r.version));
 RETURN jsonb_build_object('partyId',p_party,'status',r.status,'version',r.version);
END $compat$;

CREATE FUNCTION public.staff_shareholder_candidates(p_actor uuid,p_offset integer)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $candidates$
DECLARE items jsonb;
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner_required' USING ERRCODE='42501'; END IF;
 IF p_offset IS NULL OR p_offset NOT BETWEEN 0 AND 100000 THEN RAISE EXCEPTION 'invalid_offset' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id),'[]'::jsonb) INTO items FROM
 (SELECT p.id,p.display_name,coalesce(r.status,'not_designated') shareholder_status,coalesce(r.version,0) version,public.shareholder_eligible(p.id) eligible
 FROM public.parties p LEFT JOIN public.party_roles r ON r.party_id=p.id AND r.role_code='shareholder'
 WHERE r.id IS NOT NULL OR public.shareholder_eligible(p.id) ORDER BY p.id OFFSET p_offset LIMIT 101) q;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(items)>100 THEN items-100 ELSE items END,'hasMore',jsonb_array_length(items)>100);
END $candidates$;
REVOKE ALL ON FUNCTION public.staff_shareholder_candidates(uuid,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_shareholder_candidates(uuid,integer) TO shehnat_api_staff_review;

CREATE FUNCTION public.staff_record_shareholder_review(p_actor uuid,p_request uuid,p_version integer,p_buyer uuid,p_waiver boolean,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $review$
DECLARE ar public.approval_requests%ROWTYPE; lv public.listing_versions%ROWTYPE; l public.listings%ROWTYPE; x public.listing_shareholder_reviews%ROWTYPE; owner_actor boolean; finance_actor boolean; previous jsonb;
BEGIN
 owner_actor:=public.common_is_owner(p_actor);
 SELECT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles r ON r.id=ur.role_id AND r.is_active WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND r.code='finance') INTO finance_actor;
 IF NOT(owner_actor OR finance_actor) THEN RAISE EXCEPTION 'owner_or_finance_required' USING ERRCODE='42501'; END IF;
 IF p_version IS NULL OR p_version<1 OR p_waiver IS NULL OR (p_waiver AND p_buyer IS NULL) OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid_shareholder_review' USING ERRCODE='22023'; END IF;
 SELECT * INTO ar FROM public.approval_requests WHERE id=p_request AND subject_type='listing_review' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF ar.status<>'pending' OR ar.version<>p_version THEN RAISE EXCEPTION 'stale_version' USING ERRCODE='40001'; END IF;
 SELECT v.* INTO STRICT lv FROM public.approval_subjects sub JOIN public.listing_versions v ON v.id=sub.listing_version_id WHERE sub.id=ar.subject_id;
 SELECT * INTO STRICT l FROM public.listings WHERE id=lv.listing_id FOR UPDATE;
 IF l.status<>'in_review' OR l.current_revision<>lv.revision THEN RAISE EXCEPTION 'stale_review' USING ERRCODE='40001'; END IF;
 SELECT * INTO x FROM public.listing_shareholder_reviews WHERE listing_version_id=lv.id FOR UPDATE;
 previous:=to_jsonb(x);
 IF NOT owner_actor AND (x.listing_version_id IS NULL OR x.buyer_party_id IS DISTINCT FROM p_buyer) THEN RAISE EXCEPTION 'owner_buyer_selection_required' USING ERRCODE='42501'; END IF;
 IF p_buyer IS NOT NULL THEN
 PERFORM 1 FROM public.parties WHERE id=p_buyer FOR UPDATE;
 IF NOT public.shareholder_eligible(p_buyer) OR NOT EXISTS(SELECT 1 FROM public.party_roles WHERE party_id=p_buyer AND role_code='shareholder' AND status='active') OR p_buyer=l.manager_party_id THEN RAISE EXCEPTION 'buyer_not_eligible' USING ERRCODE='23514'; END IF;
 END IF;
 INSERT INTO public.listing_shareholder_reviews(listing_version_id,buyer_party_id,buyer_recorded_by,buyer_reason,waiver_requested,waiver_authorized_by,waiver_reason)
 VALUES(lv.id,p_buyer,p_actor,btrim(p_reason),p_waiver,CASE WHEN p_waiver THEN p_actor END,CASE WHEN p_waiver THEN btrim(p_reason) END)
 ON CONFLICT(listing_version_id) DO UPDATE SET buyer_party_id=EXCLUDED.buyer_party_id,buyer_recorded_by=CASE WHEN listing_shareholder_reviews.buyer_party_id IS DISTINCT FROM EXCLUDED.buyer_party_id THEN EXCLUDED.buyer_recorded_by ELSE listing_shareholder_reviews.buyer_recorded_by END,buyer_reason=CASE WHEN listing_shareholder_reviews.buyer_party_id IS DISTINCT FROM EXCLUDED.buyer_party_id THEN EXCLUDED.buyer_reason ELSE listing_shareholder_reviews.buyer_reason END,waiver_requested=EXCLUDED.waiver_requested,waiver_authorized_by=EXCLUDED.waiver_authorized_by,waiver_reason=EXCLUDED.waiver_reason,version=listing_shareholder_reviews.version+1,updated_at=now()
 RETURNING * INTO x;
 UPDATE public.approval_requests SET version=version+1 WHERE id=ar.id RETURNING version INTO ar.version;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','listing.shareholder_review','listing',l.id,jsonb_build_object('before',previous,'after',to_jsonb(x),'reason',btrim(p_reason),'approvalRequestId',ar.id,'financialExecutionEnabled',false));
 RETURN jsonb_build_object('buyerPartyId',x.buyer_party_id,'waiverRequested',x.waiver_requested,'version',ar.version,'financialExecutionEnabled',false);
END $review$;
REVOKE ALL ON FUNCTION public.staff_record_shareholder_review(uuid,uuid,integer,uuid,boolean,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_record_shareholder_review(uuid,uuid,integer,uuid,boolean,text) TO shehnat_api_trade;

-- Review records are non-executable until approved rules and settlement/funding adapters exist.
-- Never allow them to silently fall through to ordinary approval/funding.
CREATE FUNCTION public.staff_shareholder_review(p_actor uuid,p_request uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $read$
DECLARE ar public.approval_requests%ROWTYPE; lv public.listing_versions%ROWTYPE; l public.listings%ROWTYPE; x public.listing_shareholder_reviews%ROWTYPE; items jsonb; owner_actor boolean; finance_actor boolean;
BEGIN
 owner_actor:=public.common_is_owner(p_actor);
 SELECT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles r ON r.id=ur.role_id AND r.is_active WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND r.code='finance') INTO finance_actor;
 IF NOT(owner_actor OR finance_actor) THEN PERFORM public.trade_read_review(p_actor,p_request); END IF;
 SELECT * INTO ar FROM public.approval_requests WHERE id=p_request AND subject_type='listing_review' FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT v.* INTO STRICT lv FROM public.approval_subjects sub JOIN public.listing_versions v ON v.id=sub.listing_version_id WHERE sub.id=ar.subject_id;
 SELECT * INTO STRICT l FROM public.listings WHERE id=lv.listing_id FOR SHARE;
 IF ar.status<>'pending' OR l.status<>'in_review' OR l.current_revision<>lv.revision THEN RAISE EXCEPTION 'stale_review' USING ERRCODE='40001'; END IF;
 SELECT * INTO x FROM public.listing_shareholder_reviews WHERE listing_version_id=lv.id;
 items:='[]'::jsonb;
 IF owner_actor THEN
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.display_name,q.id),'[]'::jsonb) INTO items FROM
 (SELECT p.id,p.display_name FROM public.parties p JOIN public.party_roles r ON r.party_id=p.id AND r.role_code='shareholder' AND r.status='active' WHERE p.id<>l.manager_party_id AND public.shareholder_eligible(p.id) ORDER BY p.display_name,p.id LIMIT 101) q;
 END IF;
 RETURN jsonb_build_object('buyerPartyId',x.buyer_party_id,'buyerName',(SELECT display_name FROM public.parties WHERE id=x.buyer_party_id),'buyerEligible',coalesce(public.shareholder_eligible(x.buyer_party_id) AND EXISTS(SELECT 1 FROM public.party_roles WHERE party_id=x.buyer_party_id AND role_code='shareholder' AND status='active'),false),'waiverRequested',coalesce(x.waiver_requested,false),'version',ar.version,'canSelectBuyer',owner_actor,'canAuthorizeWaiver',owner_actor OR finance_actor,'candidates',CASE WHEN jsonb_array_length(items)>100 THEN items-100 ELSE items END,'hasMore',jsonb_array_length(items)>100,'financialExecutionEnabled',false);
END $read$;
REVOKE ALL ON FUNCTION public.staff_shareholder_review(uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_shareholder_review(uuid,uuid) TO shehnat_api_trade;

CREATE FUNCTION public.staff_listing_shareholder_flags(p_actor uuid,p_listing uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $flags$
DECLARE result jsonb;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND pm.code='listing.review') THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 SELECT jsonb_build_object('shareholderListing',coalesce(x.buyer_party_id IS NOT NULL,false),'waiverRequested',coalesce(x.waiver_requested,false),'financialExecutionEnabled',false) INTO result
 FROM public.listings l JOIN public.listing_versions v ON v.listing_id=l.id AND v.revision=l.current_revision JOIN public.approval_subjects sub ON sub.listing_version_id=v.id JOIN public.approval_requests r ON r.subject_id=sub.id JOIN public.approval_workflow_steps st ON st.id=r.current_step_id LEFT JOIN public.listing_shareholder_reviews x ON x.listing_version_id=v.id
 WHERE l.id=p_listing AND l.status='in_review' AND r.status='pending' AND public.common_can_review(p_actor,r.current_step_id) AND (r.assigned_to IS NULL OR r.assigned_to=p_actor OR (public.common_is_owner(p_actor) AND st.allow_owner_override));
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 RETURN result;
END $flags$;
REVOKE ALL ON FUNCTION public.staff_listing_shareholder_flags(uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_listing_shareholder_flags(uuid,uuid) TO shehnat_api_trade;

-- Scoped queue projection: do not grant the runtime role access to workflow tables.
CREATE FUNCTION public.staff_listing_shareholder_queue(p_actor uuid) RETURNS SETOF jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $queue$
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND pm.code='listing.review') THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 RETURN QUERY SELECT jsonb_build_object('id',l.id,'listing_number',l.listing_number,'status',l.status,'version',l.version,'name',v.name,'funding_target_cents',v.funding_target_cents::text,'expected_sale_cents',v.expected_sale_cents::text,'cycle_days',v.cycle_days,'shareholder',jsonb_build_object('shareholderListing',coalesce(x.buyer_party_id IS NOT NULL,false),'waiverRequested',coalesce(x.waiver_requested,false),'financialExecutionEnabled',false))
 FROM public.listings l JOIN public.listing_versions v ON v.listing_id=l.id AND v.revision=l.current_revision JOIN public.approval_subjects sub ON sub.listing_version_id=v.id JOIN public.approval_requests r ON r.subject_id=sub.id JOIN public.approval_workflow_steps st ON st.id=r.current_step_id LEFT JOIN public.listing_shareholder_reviews x ON x.listing_version_id=v.id
 WHERE l.status='in_review' AND r.status='pending' AND public.common_can_review(p_actor,r.current_step_id) AND (r.assigned_to IS NULL OR r.assigned_to=p_actor OR (public.common_is_owner(p_actor) AND st.allow_owner_override)) ORDER BY l.created_at,l.id LIMIT 100;
END $queue$;
REVOKE ALL ON FUNCTION public.staff_listing_shareholder_queue(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_listing_shareholder_queue(uuid) TO shehnat_api_trade;

CREATE FUNCTION public.guard_shareholder_review_release() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $guard$
BEGIN
 IF NEW.status IN ('approved','live') AND NEW.status IS DISTINCT FROM OLD.status AND EXISTS(SELECT 1 FROM public.listing_shareholder_reviews x JOIN public.listing_versions v ON v.id=x.listing_version_id WHERE v.listing_id=NEW.id AND v.revision=NEW.current_revision AND (x.buyer_party_id IS NOT NULL OR x.waiver_requested)) THEN
 RAISE EXCEPTION 'shareholder_policy_not_activated' USING ERRCODE='23514';
 END IF;
 RETURN NEW;
END $guard$;
REVOKE ALL ON FUNCTION public.guard_shareholder_review_release() FROM PUBLIC;
CREATE TRIGGER a_guard_shareholder_review_release BEFORE UPDATE OF status ON public.listings FOR EACH ROW EXECUTE FUNCTION public.guard_shareholder_review_release();
COMMIT;
