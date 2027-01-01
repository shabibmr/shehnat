BEGIN;
-- Owner-only reads for the Admin Deal Broker list and profile. Lifecycle and
-- exposure commands from 076 are unchanged; 076's directory function stays.

-- Same rows the exposure check at submission and final approval adds up.
CREATE FUNCTION public.deal_broker_exposure_used(p_party uuid)
RETURNS numeric LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT coalesce(sum(v.funding_target_cents),0) FROM public.listings x
 JOIN public.listing_versions v ON v.listing_id=x.id AND v.revision=x.current_revision
 WHERE x.manager_party_id=p_party AND x.status IN ('in_review','awaiting_terms','approved','live')
$$;
REVOKE ALL ON FUNCTION public.deal_broker_exposure_used(uuid) FROM PUBLIC;

-- Newest first. The search term is matched literally (no LIKE wildcards).
CREATE FUNCTION public.owner_deal_broker_list(p_actor uuid,p_before uuid,p_limit integer,p_q text,p_status text,p_kyc text,p_country uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb; items jsonb; more boolean; term text:=lower(btrim(p_q));
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner_required' USING ERRCODE='42501'; END IF;
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'invalid page size' USING ERRCODE='22023'; END IF;
 IF (p_q IS NOT NULL AND length(term) NOT BETWEEN 2 AND 100)
  OR (p_status IS NOT NULL AND p_status NOT IN ('active','suspended','revoked'))
  OR (p_kyc IS NOT NULL AND p_kyc NOT IN ('approved','pending','returned','rejected','expired'))
 THEN RAISE EXCEPTION 'invalid filter' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.party_id DESC),'[]'::jsonb) INTO result FROM (
   SELECT m.party_id,m.trading_name,m.exposure_limit::text AS exposure_limit_cents,
     m.version AS profile_version,r.status AS role_status,r.version AS role_version,
     pt.party_number,pt.display_name,u.email,m.registration_country_id,pt.kyc_status,
     public.deal_broker_exposure_used(m.party_id)::text AS exposure_used_cents,
     (SELECT count(*) FROM public.listings l WHERE l.manager_party_id=m.party_id AND l.status='live') AS live_listing_count,
     m.approved_at
   FROM public.manager_profiles m
   JOIN public.party_roles r ON r.party_id=m.party_id AND r.role_code='manager'
   JOIN public.parties pt ON pt.id=m.party_id
   JOIN public.users u ON u.id=pt.user_id
   WHERE (p_before IS NULL OR m.party_id<p_before)
     AND (p_status IS NULL OR r.status=p_status)
     AND (p_kyc IS NULL OR pt.kyc_status=p_kyc)
     AND (p_country IS NULL OR m.registration_country_id=p_country)
     AND (term IS NULL OR strpos(lower(coalesce(m.trading_name,'')),term)>0 OR strpos(lower(pt.display_name),term)>0
       OR starts_with(lower(pt.party_number),term) OR starts_with(lower(u.email),term))
   ORDER BY m.party_id DESC LIMIT (p_limit+1)
 ) q;
 more:=jsonb_array_length(result)>p_limit;
 items:=CASE WHEN more THEN result-p_limit ELSE result END;
 RETURN jsonb_build_object('items',items,'hasMore',more,
   'nextCursor',CASE WHEN more THEN items->(p_limit-1)->>'party_id' ELSE NULL END);
END $$;

-- One broker. Blockers repeat the checks of owner_deal_broker_status, which
-- stays the authority; they only tell the owner why a button is unavailable.
-- Volatile: every successful read is audited.
CREATE FUNCTION public.owner_deal_broker_profile(p_actor uuid,p_party uuid,p_request_id text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pt public.parties%ROWTYPE; m public.manager_profiles%ROWTYPE; r public.party_roles%ROWTYPE; u public.users%ROWTYPE;
 used numeric; complete boolean; suspend_blockers text[]:='{}'; reactivate_blockers text[]:='{}'; counts jsonb; restrictions jsonb;
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner_required' USING ERRCODE='42501'; END IF;
 SELECT * INTO m FROM public.manager_profiles WHERE party_id=p_party;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO r FROM public.party_roles WHERE party_id=p_party AND role_code='manager';
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO pt FROM public.parties WHERE id=p_party;
 SELECT * INTO u FROM public.users WHERE id=pt.user_id;

 IF EXISTS(SELECT 1 FROM public.listings WHERE manager_party_id=p_party AND status NOT IN ('draft','returned','rejected','withdrawn','cancelled','completed'))
  THEN suspend_blockers:=suspend_blockers||'open_listings'::text; END IF;
 IF EXISTS(SELECT 1 FROM public.party_roles WHERE party_id=p_party AND role_code='shareholder' AND status='active')
  THEN suspend_blockers:=suspend_blockers||'active_shareholder'::text; END IF;

 IF pt.status<>'active' THEN reactivate_blockers:=reactivate_blockers||'party_not_active'::text; END IF;
 IF pt.kyc_status<>'approved' THEN reactivate_blockers:=reactivate_blockers||'kyc_not_approved'::text; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.countries WHERE id=m.registration_country_id AND is_active)
  OR EXISTS(SELECT 1 FROM public.country_restrictions WHERE country_id IN (pt.residence_country_id,m.registration_country_id) AND restriction_type IN ('registration','all') AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now()) AND revoked_at IS NULL)
  THEN reactivate_blockers:=reactivate_blockers||'country_restricted'::text; END IF;
 IF m.exposure_limit IS NULL OR m.exposure_limit<=0 THEN reactivate_blockers:=reactivate_blockers||'no_exposure_limit'::text; END IF;
 IF u.account_type<>'customer' OR u.status<>'active' THEN reactivate_blockers:=reactivate_blockers||'user_not_active'::text; END IF;
 IF EXISTS(SELECT 1 FROM public.party_restrictions WHERE party_id=p_party AND restriction_type IN ('listing_block','account_suspension') AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now()) AND released_at IS NULL)
  THEN reactivate_blockers:=reactivate_blockers||'active_restriction'::text; END IF;

 complete:=r.revoked_at IS NULL AND m.approved_at IS NOT NULL AND r.approved_at IS NOT NULL AND r.approved_by IS NOT NULL;
 used:=public.deal_broker_exposure_used(p_party);
 SELECT coalesce(jsonb_object_agg(q.status,q.n),'{}'::jsonb) INTO counts
  FROM (SELECT status,count(*) AS n FROM public.listings WHERE manager_party_id=p_party GROUP BY status) q;
 SELECT coalesce(jsonb_agg(jsonb_build_object('type',x.restriction_type,'reason',x.reason,'effectiveFrom',x.effective_from,'effectiveTo',x.effective_to) ORDER BY x.effective_from DESC,x.id),'[]'::jsonb) INTO restrictions
  FROM public.party_restrictions x WHERE x.party_id=p_party AND x.released_at IS NULL AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now());

 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id,details)
 VALUES(p_actor,'user','manager.profile_view','manager_profile',m.id,p_request_id,jsonb_build_object('partyId',p_party));

 RETURN jsonb_build_object(
  'partyId',p_party,'profileVersion',m.version,'roleVersion',r.version,'roleStatus',r.status,'kycStatus',pt.kyc_status,
  'party',jsonb_build_object('partyNumber',pt.party_number,'displayName',pt.display_name,'email',u.email,'userStatus',u.status,
    'nationalityId',pt.nationality_id,'residenceCountryId',pt.residence_country_id,'kycVerifiedAt',pt.kyc_verified_at,'createdAt',pt.created_at),
  'trading',jsonb_build_object('name',m.trading_name,'registrationCountryId',m.registration_country_id,'registrationNumber',m.registration_number,
    'activities',m.trading_activities,'yearsOfExperience',m.years_of_experience,'previousShipmentCount',m.previous_shipment_count,'approvedAt',m.approved_at),
  'exposure',jsonb_build_object('limitCents',m.exposure_limit::text,'usedCents',used::text,
    'availableCents',CASE WHEN m.exposure_limit IS NULL THEN NULL ELSE greatest(m.exposure_limit-used,0)::text END),
  'listingCounts',counts,'restrictions',restrictions,
  'actions',jsonb_build_object(
    'canSuspend',complete AND r.status='active' AND cardinality(suspend_blockers)=0,'suspendBlockers',to_jsonb(suspend_blockers),
    'canReactivate',complete AND r.status='suspended' AND cardinality(reactivate_blockers)=0,'reactivateBlockers',to_jsonb(reactivate_blockers)));
END $$;

-- The broker's own application evidence only; listing and shipment files are
-- linked to listing versions and are excluded. One row per stored file version.
CREATE FUNCTION public.owner_deal_broker_documents(p_actor uuid,p_party uuid,p_before uuid,p_limit integer)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb; items jsonb; more boolean;
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner_required' USING ERRCODE='42501'; END IF;
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'invalid page size' USING ERRCODE='22023'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.manager_profiles WHERE party_id=p_party) THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q."versionId" DESC),'[]'::jsonb) INTO result FROM (
  SELECT * FROM (
   SELECT DISTINCT ON (dv.id) dv.id AS "versionId",d.document_type AS "documentType",l.purpose,ap.application_number AS "applicationNumber",
     av.revision,dv.original_filename AS "fileName",dv.mime_type AS "mimeType",dv.size_bytes::text AS "sizeBytes",dv.scan_status AS "scanStatus",
     CASE WHEN dv.uploaded_by=pt.user_id THEN 'applicant' ELSE 'staff' END AS "uploadedBy",dv.created_at AS "uploadedAt"
   FROM public.documents d
   JOIN public.parties pt ON pt.id=d.owner_party_id
   JOIN public.document_versions dv ON dv.document_id=d.id
   JOIN public.document_links l ON l.document_version_id=dv.id
   JOIN public.application_versions av ON av.id=l.application_version_id
   JOIN public.applications ap ON ap.id=av.application_id AND ap.party_id=p_party
   WHERE d.owner_party_id=p_party AND (p_before IS NULL OR dv.id<p_before)
   ORDER BY dv.id,av.submitted_at DESC,av.revision DESC,l.purpose
  ) latest ORDER BY latest."versionId" DESC LIMIT (p_limit+1)
 ) q;
 more:=jsonb_array_length(result)>p_limit;
 items:=CASE WHEN more THEN result-p_limit ELSE result END;
 RETURN jsonb_build_object('items',items,'hasMore',more,'nextCursor',CASE WHEN more THEN items->(p_limit-1)->>'versionId' ELSE NULL END);
END $$;

-- Storage pointer for one download, only for a clean file in the list above.
-- Records the access; the caller rolls back if the bytes cannot be returned.
CREATE FUNCTION public.owner_deal_broker_document(p_actor uuid,p_party uuid,p_version uuid,p_request_id text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE dv public.document_versions%ROWTYPE;
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner_required' USING ERRCODE='42501'; END IF;
 IF p_request_id IS NULL OR length(p_request_id) NOT BETWEEN 1 AND 200 THEN RAISE EXCEPTION 'invalid download' USING ERRCODE='22023'; END IF;
 SELECT v.* INTO dv FROM public.document_versions v
 JOIN public.documents d ON d.id=v.document_id AND d.owner_party_id=p_party
 WHERE v.id=p_version AND v.scan_status='clean'
  AND EXISTS(SELECT 1 FROM public.manager_profiles WHERE party_id=p_party)
  AND EXISTS(SELECT 1 FROM public.document_links l
    JOIN public.application_versions av ON av.id=l.application_version_id
    JOIN public.applications ap ON ap.id=av.application_id AND ap.party_id=p_party
    WHERE l.document_version_id=v.id);
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 INSERT INTO public.document_access_logs(document_version_id,actor_id,action,request_id) VALUES(dv.id,p_actor,'download',p_request_id);
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id,details)
 VALUES(p_actor,'user','manager.document_view','document_version',dv.id,p_request_id,jsonb_build_object('partyId',p_party));
 RETURN jsonb_build_object('storage_key',dv.storage_key,'encryption_key_id',dv.encryption_key_id,'sha256',dv.sha256,'mime_type',dv.mime_type);
END $$;

-- Masked: never the account number, IBAN, fingerprint or proof file.
CREATE FUNCTION public.owner_deal_broker_bank_accounts(p_actor uuid,p_party uuid,p_before uuid,p_limit integer)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb; items jsonb; more boolean;
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner_required' USING ERRCODE='42501'; END IF;
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'invalid page size' USING ERRCODE='22023'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.manager_profiles WHERE party_id=p_party) THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id DESC),'[]'::jsonb) INTO result FROM (
  SELECT b.id,b.bank_name AS "bankName",b.bank_country_id AS "bankCountryId",b.account_holder_name AS "accountHolderName",
    b.account_last_four AS "lastFour",b.verification_status AS status,b.is_default AS "isDefault",b.is_active AS "isActive",b.submitted_at AS "submittedAt"
  FROM public.party_bank_accounts b WHERE b.party_id=p_party AND (p_before IS NULL OR b.id<p_before)
  ORDER BY b.id DESC LIMIT (p_limit+1)
 ) q;
 more:=jsonb_array_length(result)>p_limit;
 items:=CASE WHEN more THEN result-p_limit ELSE result END;
 RETURN jsonb_build_object('items',items,'hasMore',more,'nextCursor',CASE WHEN more THEN items->(p_limit-1)->>'id' ELSE NULL END);
END $$;

-- Submitted applications of this party; unsubmitted drafts stay private.
CREATE FUNCTION public.owner_deal_broker_applications(p_actor uuid,p_party uuid,p_before uuid,p_limit integer)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb; items jsonb; more boolean;
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner_required' USING ERRCODE='42501'; END IF;
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'invalid page size' USING ERRCODE='22023'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.manager_profiles WHERE party_id=p_party) THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id DESC),'[]'::jsonb) INTO result FROM (
  SELECT a.id,a.application_number AS "applicationNumber",a.application_type AS "applicationType",a.status,a.current_revision AS revision,
    a.submitted_at AS "submittedAt",coalesce(a.approved_at,a.rejected_at) AS "decidedAt",a.decision_reason AS "decisionReason"
  FROM public.applications a WHERE a.party_id=p_party AND a.status<>'draft' AND (p_before IS NULL OR a.id<p_before)
  ORDER BY a.id DESC LIMIT (p_limit+1)
 ) q;
 more:=jsonb_array_length(result)>p_limit;
 items:=CASE WHEN more THEN result-p_limit ELSE result END;
 RETURN jsonb_build_object('items',items,'hasMore',more,'nextCursor',CASE WHEN more THEN items->(p_limit-1)->>'id' ELSE NULL END);
END $$;

CREATE FUNCTION public.owner_deal_broker_status_history(p_actor uuid,p_party uuid,p_before uuid,p_limit integer)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb; items jsonb; more boolean; role_id uuid;
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner_required' USING ERRCODE='42501'; END IF;
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'invalid page size' USING ERRCODE='22023'; END IF;
 SELECT r.id INTO role_id FROM public.party_roles r JOIN public.manager_profiles m ON m.party_id=r.party_id WHERE r.party_id=p_party AND r.role_code='manager';
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id DESC),'[]'::jsonb) INTO result FROM (
  SELECT a.id,a.created_at AS "createdAt",a.details->>'from' AS "from",a.details->>'to' AS "to",a.details->>'reason' AS reason,
    a.actor_id AS "actorId",coalesce(u.staff_display_name,u.email) AS "actorName"
  FROM public.audit_logs a LEFT JOIN public.users u ON u.id=a.actor_id
  WHERE a.entity_type='party_role' AND a.entity_id=role_id AND a.action IN ('manager.role.active','manager.role.suspended')
    AND (p_before IS NULL OR a.id<p_before)
  ORDER BY a.id DESC LIMIT (p_limit+1)
 ) q;
 more:=jsonb_array_length(result)>p_limit;
 items:=CASE WHEN more THEN result-p_limit ELSE result END;
 RETURN jsonb_build_object('items',items,'hasMore',more,'nextCursor',CASE WHEN more THEN items->(p_limit-1)->>'id' ELSE NULL END);
END $$;

REVOKE ALL ON FUNCTION
 public.owner_deal_broker_list(uuid,uuid,integer,text,text,text,uuid),
 public.owner_deal_broker_profile(uuid,uuid,text),
 public.owner_deal_broker_documents(uuid,uuid,uuid,integer),
 public.owner_deal_broker_document(uuid,uuid,uuid,text),
 public.owner_deal_broker_bank_accounts(uuid,uuid,uuid,integer),
 public.owner_deal_broker_applications(uuid,uuid,uuid,integer),
 public.owner_deal_broker_status_history(uuid,uuid,uuid,integer)
 FROM PUBLIC;
GRANT EXECUTE ON FUNCTION
 public.owner_deal_broker_list(uuid,uuid,integer,text,text,text,uuid),
 public.owner_deal_broker_profile(uuid,uuid,text),
 public.owner_deal_broker_documents(uuid,uuid,uuid,integer),
 public.owner_deal_broker_document(uuid,uuid,uuid,text),
 public.owner_deal_broker_bank_accounts(uuid,uuid,uuid,integer),
 public.owner_deal_broker_applications(uuid,uuid,uuid,integer),
 public.owner_deal_broker_status_history(uuid,uuid,uuid,integer)
 TO shehnat_api_staff_review;
COMMIT;
