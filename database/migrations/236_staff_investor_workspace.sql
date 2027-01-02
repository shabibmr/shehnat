BEGIN;
-- ADW-006/007/008: staff investor hub, directory and profile. Read-only.
-- Every customer party is listed: identity KYC approval is what activates the
-- investor role, so a Deal Broker is also an investor and is labelled by role.

CREATE FUNCTION public.staff_holds_permission(p_actor uuid,p_code text) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL
  JOIN public.roles r ON r.id=ur.role_id AND r.is_active JOIN public.role_permissions rp ON rp.role_id=r.id
  JOIN public.permissions pm ON pm.id=rp.permission_id
  WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND pm.code=p_code);
$$;
REVOKE ALL ON FUNCTION public.staff_holds_permission(uuid,text) FROM PUBLIC;

-- Expiry of the ID behind the most recently approved identity application.
-- NULL means no date was recorded (approved before migration 233) or never approved.
CREATE FUNCTION public.party_identity_expiry(p_party uuid) RETURNS date
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT e.expiry_date FROM public.applications a
 JOIN public.application_versions v ON v.application_id=a.id AND v.revision=a.current_revision
 LEFT JOIN public.identity_document_expiries e ON e.application_version_id=v.id
 WHERE a.party_id=p_party AND a.application_type IN ('identity_kyc','kyc_renewal') AND a.status='approved'
 ORDER BY a.approved_at DESC,a.id DESC LIMIT 1;
$$;
REVOKE ALL ON FUNCTION public.party_identity_expiry(uuid) FROM PUBLIC;

CREATE FUNCTION public.staff_investor_hub(p_actor uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb; money jsonb;
BEGIN
 IF NOT (public.staff_holds_permission(p_actor,'application.review') OR public.staff_holds_permission(p_actor,'treasury.manage')) THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 SELECT jsonb_build_object('total',count(*)::text,
  'suspended',count(*) FILTER (WHERE status<>'active')::text,
  'kycStatuses',coalesce((SELECT jsonb_object_agg(k.kyc_status,k.n::text) FROM (SELECT kyc_status,count(*) n FROM public.parties GROUP BY kyc_status) k),'{}'::jsonb),
  'idExpiring',count(*) FILTER (WHERE expiry BETWEEN current_date AND current_date+30)::text,
  'idExpired',count(*) FILTER (WHERE expiry<current_date)::text)
 INTO result FROM (SELECT p.status,public.party_identity_expiry(p.id) expiry FROM public.parties p) q;
 IF public.staff_holds_permission(p_actor,'treasury.manage') THEN
  SELECT jsonb_build_object(
   'walletBalanceCents',(SELECT coalesce(sum(balance_cents),0)::text FROM public.ledger_balances WHERE kind='wallet'),
   'investedCents',((SELECT coalesce(sum(amount_cents),0) FROM public.contributions WHERE source='investor')
     -(SELECT coalesce(sum(cr.amount_cents),0) FROM public.contribution_refunds cr JOIN public.contributions c ON c.id=cr.contribution_id WHERE c.source='investor'))::text,
   'withdrawalCount',count(*)::text,'withdrawalCents',coalesce(sum(amount_cents),0)::text)
  INTO money FROM public.withdrawals WHERE status IN ('pending','review','approved','processing');
 END IF;
 RETURN result||jsonb_build_object('money',money,'asOf',statement_timestamp());
END $$;
REVOKE ALL ON FUNCTION public.staff_investor_hub(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_investor_hub(uuid) TO shehnat_api_staff_review;

-- Newest first (party ids are UUIDv7). p_expiry: 'expiring' is today to 30 days ahead.
CREATE FUNCTION public.staff_investor_directory(p_actor uuid,p_search text,p_status text,p_kyc text,p_expiry text,p_after uuid,p_limit integer)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE rows_v jsonb; items jsonb; more boolean; needle text:=lower(nullif(btrim(p_search),''));
BEGIN
 IF NOT (public.staff_holds_permission(p_actor,'application.review') OR public.staff_holds_permission(p_actor,'treasury.manage')) THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 OR length(needle)>200
  OR p_status NOT IN ('active','suspended','closed')
  OR p_expiry NOT IN ('expiring','expired') THEN RAISE EXCEPTION 'invalid request' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q."partyId" DESC),'[]'::jsonb) INTO rows_v FROM (
  SELECT p.id "partyId",p.party_number "partyNumber",p.display_name "displayName",u.email::text email,p.status,p.kyc_status "kycStatus",
   public.party_identity_expiry(p.id) "idExpiryDate",
   EXISTS(SELECT 1 FROM public.party_roles r WHERE r.party_id=p.id AND r.role_code='manager' AND r.status IN ('active','suspended')) "dealBroker",
   p.created_at "createdAt"
  FROM public.parties p JOIN public.users u ON u.id=p.user_id
  WHERE (p_after IS NULL OR p.id<p_after) AND (p_status IS NULL OR p.status=p_status) AND (p_kyc IS NULL OR p.kyc_status=p_kyc)
   AND (needle IS NULL OR position(needle IN lower(p.party_number))>0 OR position(needle IN lower(p.display_name))>0 OR position(needle IN lower(u.email::text))>0)
   AND (p_expiry IS NULL OR (p_expiry='expired' AND public.party_identity_expiry(p.id)<current_date)
    OR (p_expiry='expiring' AND public.party_identity_expiry(p.id) BETWEEN current_date AND current_date+30))
  ORDER BY p.id DESC LIMIT p_limit+1) q;
 more:=jsonb_array_length(rows_v)>p_limit;
 items:=CASE WHEN more THEN rows_v-p_limit ELSE rows_v END;
 RETURN jsonb_build_object('items',items,'hasMore',more,'nextCursor',CASE WHEN more THEN items->(p_limit-1)->>'partyId' END);
END $$;
REVOKE ALL ON FUNCTION public.staff_investor_directory(uuid,text,text,text,text,uuid,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_investor_directory(uuid,text,text,text,text,uuid,integer) TO shehnat_api_staff_review;

-- Each group is NULL when the actor lacks its permission, so the page can say
-- "no access" rather than "empty". Never returns secrets, ID numbers or full
-- bank numbers. Opening a profile is audited because it discloses identity data.
CREATE FUNCTION public.staff_investor_profile(p_actor uuid,p_party uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE p public.parties%ROWTYPE; u public.users%ROWTYPE; review boolean; treasury boolean; result jsonb;
BEGIN
 review:=public.staff_holds_permission(p_actor,'application.review'); treasury:=public.staff_holds_permission(p_actor,'treasury.manage');
 IF NOT (review OR treasury) THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 SELECT * INTO p FROM public.parties WHERE id=p_party;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO STRICT u FROM public.users WHERE id=p.user_id;
 result:=jsonb_build_object('partyId',p.id,
  'account',jsonb_build_object('partyNumber',p.party_number,'displayName',p.display_name,'email',u.email,'emailVerifiedAt',u.email_verified_at,
   'loginStatus',u.status,'status',p.status,'kycStatus',p.kyc_status,'kycVerifiedAt',p.kyc_verified_at,'idExpiryDate',public.party_identity_expiry(p.id),
   'preferredLanguage',p.preferred_language,'createdAt',p.created_at,
   'activeRestrictions',(SELECT count(*) FROM public.party_restrictions x WHERE x.party_id=p.id AND x.released_at IS NULL AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now())),
   'roles',(SELECT coalesce(jsonb_agg(jsonb_build_object('role',r.role_code,'status',r.status) ORDER BY r.role_code),'[]'::jsonb) FROM public.party_roles r WHERE r.party_id=p.id)),
  'identity',CASE WHEN review THEN jsonb_build_object('firstName',p.first_name,'middleName',p.middle_name,'lastName',p.last_name,'dateOfBirth',p.date_of_birth,
    'nationality',(SELECT name FROM public.countries WHERE id=p.nationality_id),'residence',(SELECT name FROM public.countries WHERE id=p.residence_country_id),
    'occupation',p.occupation,'sourceOfFunds',p.source_of_funds,
    'mobile',(SELECT jsonb_build_object('value',c.value,'verifiedAt',c.verified_at) FROM public.party_contacts c WHERE c.party_id=p.id AND c.contact_type='mobile' AND c.is_primary AND c.is_active ORDER BY c.id DESC LIMIT 1),
    'address',(SELECT jsonb_build_object('line1',a.address_line_1,'line2',a.address_line_2,'city',a.city,'region',a.state_region,'postalCode',a.postal_code,'country',co.name) FROM public.party_addresses a JOIN public.countries co ON co.id=a.country_id WHERE a.party_id=p.id AND a.address_type='residential' AND a.is_primary AND a.is_active ORDER BY a.id DESC LIMIT 1)) END,
  'applications',CASE WHEN review THEN (SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q."createdAt" DESC,q.id DESC),'[]'::jsonb) FROM (
    SELECT a.id,a.application_number "applicationNumber",a.application_type "type",a.status,a.current_revision "revision",a.submitted_at "submittedAt",a.created_at "createdAt",a.decision_reason "decisionReason",
     (SELECT e.expiry_date FROM public.application_versions v JOIN public.identity_document_expiries e ON e.application_version_id=v.id WHERE v.application_id=a.id AND v.revision=a.current_revision) "idExpiryDate",
     (SELECT r.id FROM public.application_versions v JOIN public.approval_subjects s ON s.application_version_id=v.id JOIN public.approval_requests r ON r.subject_id=s.id WHERE v.application_id=a.id AND v.revision=a.current_revision AND r.status='pending' LIMIT 1) "pendingRequestId"
    FROM public.applications a WHERE a.party_id=p.id ORDER BY a.created_at DESC,a.id DESC LIMIT 50) q) END,
  'documents',CASE WHEN review THEN (SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q."createdAt" DESC,q.id DESC),'[]'::jsonb) FROM (
    SELECT d.id,d.document_type "type",d.status,d.created_at "createdAt",
     (SELECT v.scan_status FROM public.document_versions v WHERE v.document_id=d.id ORDER BY v.revision DESC LIMIT 1) "scanStatus",
     (SELECT coalesce(s.staff_display_name,s.email)::text FROM public.users s WHERE s.id=d.created_by AND s.account_type='staff') "uploadedByStaff"
    FROM public.documents d WHERE d.owner_party_id=p.id AND d.document_type IN ('photo_id','proof_of_address') ORDER BY d.created_at DESC,d.id DESC LIMIT 50) q) END,
  'bankAccounts',CASE WHEN public.staff_holds_permission(p_actor,'bank.verify') THEN (SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q."createdAt" DESC,q.id DESC),'[]'::jsonb) FROM (
    SELECT b.id,b.bank_name "bankName",co.name "country",b.account_last_four "lastFour",b.verification_status "status",b.is_default "isDefault",b.created_at "createdAt"
    FROM public.party_bank_accounts b JOIN public.countries co ON co.id=b.bank_country_id WHERE b.party_id=p.id AND b.is_active ORDER BY b.created_at DESC,b.id DESC LIMIT 50) q) END,
  'money',CASE WHEN treasury THEN jsonb_build_object(
    'walletBalanceCents',(SELECT coalesce(sum(balance_cents),0)::text FROM public.ledger_balances WHERE party_id=p.id AND kind='wallet'),
    'investedCents',((SELECT coalesce(sum(amount_cents),0) FROM public.contributions WHERE party_id=p.id AND source='investor')
      -(SELECT coalesce(sum(cr.amount_cents),0) FROM public.contribution_refunds cr JOIN public.contributions c ON c.id=cr.contribution_id WHERE c.party_id=p.id AND c.source='investor'))::text) END);
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','investor.profile_view','party',p.id);
 RETURN result;
END $$;
REVOKE ALL ON FUNCTION public.staff_investor_profile(uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_investor_profile(uuid,uuid) TO shehnat_api_staff_review;
COMMIT;
