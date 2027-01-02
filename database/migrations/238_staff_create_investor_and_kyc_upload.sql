BEGIN;
-- ADW-012/013. Staff create an investor and prepare their KYC. The account has
-- no login until its owner signs in with that verified email. Only the investor
-- can submit, because submitting is what accepts the terms and declarations.

-- Who entered KYC details for a party. Uploaders are on document_versions.
CREATE TABLE public.investor_kyc_preparers(
 party_id uuid NOT NULL REFERENCES public.parties(id) ON DELETE RESTRICT,
 actor_id uuid NOT NULL REFERENCES public.users(id) ON DELETE RESTRICT,
 first_prepared_at timestamptz NOT NULL DEFAULT now(),
 PRIMARY KEY(party_id,actor_id));
REVOKE ALL ON public.investor_kyc_preparers FROM PUBLIC;

CREATE FUNCTION public.staff_create_investor(p_actor uuid,p_email text,p_first text,p_display text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE uid uuid; pid uuid; rid uuid; mail text:=lower(btrim(p_email));
BEGIN
 IF NOT public.staff_holds_permission(p_actor,'application.review') THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF mail IS NULL OR length(mail)>254 OR mail !~ '^[^@[:space:]]+@[^@[:space:]]+[.][^@[:space:]]+$' OR coalesce(length(btrim(p_first)),0) NOT BETWEEN 1 AND 100 OR coalesce(length(btrim(p_display)),0) NOT BETWEEN 1 AND 200 THEN RAISE EXCEPTION 'invalid investor' USING ERRCODE='22023'; END IF;
 SELECT id INTO STRICT rid FROM public.roles WHERE code='customer' AND is_active FOR SHARE;
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES(mail,'!external-oidc-disabled','customer','pending_verification') ON CONFLICT DO NOTHING RETURNING id INTO uid;
 IF uid IS NULL THEN RAISE EXCEPTION 'email_in_use' USING ERRCODE='23505'; END IF;
 INSERT INTO public.parties(user_id,party_number,first_name,display_name,status,kyc_status) VALUES(uid,left(uuidv7()::text,30),btrim(p_first),btrim(p_display),'active','not_submitted') RETURNING id INTO pid;
 INSERT INTO public.user_roles(user_id,role_id) VALUES(uid,rid);
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','investor.create','party',pid);
 RETURN jsonb_build_object('partyId',pid);
END $$;

-- As before, plus: an account staff created and nobody has signed in to yet is
-- linked instead of refused. The caller has already verified the email claim.
-- The legal name staff prepared is kept; the investor can correct it in KYC.
CREATE OR REPLACE FUNCTION public.iam_register_customer(p_issuer text,p_subject text,p_email text,p_first text,p_display text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE uid uuid; pid uuid; rid uuid;
BEGIN
 IF p_issuer IS NULL OR p_subject IS NULL OR p_email IS NULL OR p_first IS NULL OR p_display IS NULL OR length(p_issuer) NOT BETWEEN 1 AND 2048 OR length(p_subject) NOT BETWEEN 1 AND 255 OR length(btrim(p_email)) NOT BETWEEN 3 AND 254 OR position('@' IN p_email)=0 OR length(btrim(p_first)) NOT BETWEEN 1 AND 100 OR length(btrim(p_display)) NOT BETWEEN 1 AND 200 THEN RAISE EXCEPTION 'invalid registration'; END IF;
 SELECT id INTO rid FROM public.roles WHERE code='customer' AND is_active FOR SHARE;
 IF rid IS NULL THEN RAISE EXCEPTION 'customer role missing'; END IF;
 SELECT u.id,p.id INTO uid,pid FROM public.users u JOIN public.parties p ON p.user_id=u.id WHERE u.email=lower(btrim(p_email)) AND u.account_type='customer' AND u.status='pending_verification' AND u.oidc_issuer IS NULL AND p.status='active' FOR UPDATE OF u,p;
 IF FOUND THEN
  UPDATE public.users SET oidc_issuer=p_issuer,oidc_subject=p_subject,status='active',email_verified_at=now(),version=version+1,updated_at=now() WHERE id=uid;
  UPDATE public.parties SET display_name=btrim(p_display),version=version+1,updated_at=now() WHERE id=pid;
  INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(uid,'user','registration','party',pid,jsonb_build_object('linkedStaffCreated',true));
  RETURN jsonb_build_object('userId',uid,'partyId',pid);
 END IF;
 INSERT INTO public.users(email,password_hash,account_type,status,email_verified_at,oidc_issuer,oidc_subject)
 VALUES(lower(btrim(p_email)),'!external-oidc-disabled','customer','active',now(),p_issuer,p_subject) ON CONFLICT DO NOTHING RETURNING id INTO uid;
 IF uid IS NULL THEN RAISE EXCEPTION 'identity conflict' USING ERRCODE='23505'; END IF;
 INSERT INTO public.parties(user_id,party_number,first_name,display_name,status,kyc_status)
 VALUES(uid,left(uuidv7()::text,30),btrim(p_first),btrim(p_display),'active','not_submitted') RETURNING id INTO pid;
 INSERT INTO public.user_roles(user_id,role_id) VALUES(uid,rid);
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(uid,'user','registration','party',pid);
 RETURN jsonb_build_object('userId',uid,'partyId',pid);
END $$;

-- What staff may prepare now: 'first_kyc' or 'renewal'. Anything else is why not.
CREATE FUNCTION public.kyc_preparation_state(p_party uuid) RETURNS text
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT CASE WHEN p.status<>'active' OR u.status NOT IN ('active','pending_verification') THEN 'inactive'
  WHEN p.kyc_status IN ('not_submitted','returned') THEN 'first_kyc'
  WHEN p.kyc_status='pending' THEN 'under_review'
  WHEN p.kyc_status<>'approved' THEN 'rejected'
  WHEN NOT public.kyc_renewal_enabled() THEN 'renewals_off'
  WHEN EXISTS(SELECT 1 FROM public.applications a WHERE a.party_id=p.id AND a.application_type='kyc_renewal' AND a.status IN ('submitted','under_review')) THEN 'under_review'
  ELSE 'renewal' END
 FROM public.parties p JOIN public.users u ON u.id=p.user_id WHERE p.id=p_party;
$$;

-- Details are returned only while staff may still edit them.
CREATE FUNCTION public.staff_read_kyc_preparation(p_actor uuid,p_party uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE p public.parties%ROWTYPE; u public.users%ROWTYPE; state text; details jsonb;
BEGIN
 IF NOT public.staff_holds_permission(p_actor,'application.review') THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 SELECT * INTO p FROM public.parties WHERE id=p_party;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO STRICT u FROM public.users WHERE id=p.user_id;
 state:=public.kyc_preparation_state(p.id);
 IF state='first_kyc' AND p.kyc_status='not_submitted' THEN
  details:=jsonb_build_object('firstName',p.first_name,'lastName',p.last_name,'dateOfBirth',p.date_of_birth,'nationalityId',p.nationality_id,'residenceId',p.residence_country_id,'occupation',p.occupation,'sourceOfFunds',p.source_of_funds,
   'mobile',(SELECT c.value FROM public.party_contacts c WHERE c.party_id=p.id AND c.contact_type='mobile' AND c.is_primary AND c.is_active),
   'address',(SELECT jsonb_build_object('line1',a.address_line_1,'line2',a.address_line_2,'city',a.city,'region',a.state_region,'postalCode',a.postal_code) FROM public.party_addresses a WHERE a.party_id=p.id AND a.address_type='residential' AND a.is_primary AND a.is_active));
 END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','investor.kyc_preparation_view','party',p.id);
 RETURN jsonb_build_object('partyId',p.id,'version',p.version,'displayName',p.display_name,'email',u.email,'signedIn',u.oidc_issuer IS NOT NULL,'state',state,'details',details);
END $$;

-- Replaces the prepared details as a whole. Everything except the first name may
-- be left for the investor; nothing here is submitted or approved.
CREATE FUNCTION public.staff_save_kyc_details(p_actor uuid,p_party uuid,p_version integer,p_details jsonb) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE p public.parties%ROWTYPE; d jsonb; addr jsonb; dob date; nat uuid; res uuid; phone text;
BEGIN
 IF NOT public.staff_holds_permission(p_actor,'application.review') THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF p_version IS NULL OR jsonb_typeof(p_details) IS DISTINCT FROM 'object' THEN RAISE EXCEPTION 'invalid details' USING ERRCODE='22023'; END IF;
 SELECT * INTO p FROM public.parties WHERE id=p_party FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF public.kyc_preparation_state(p.id)<>'first_kyc' OR p.kyc_status<>'not_submitted' THEN RAISE EXCEPTION 'kyc_preparation_closed' USING ERRCODE='23514'; END IF;
 IF p.version<>p_version THEN RAISE EXCEPTION 'stale_version' USING ERRCODE='40001'; END IF;
 SELECT coalesce(jsonb_object_agg(key,btrim(value)),'{}'::jsonb) INTO d FROM jsonb_each_text(p_details-'address') WHERE btrim(value)<>'';
 SELECT jsonb_object_agg(key,btrim(value)) INTO addr FROM jsonb_each_text(CASE WHEN jsonb_typeof(p_details->'address')='object' THEN p_details->'address' ELSE '{}'::jsonb END) WHERE btrim(value)<>'';
 dob:=(d->>'dateOfBirth')::date; nat:=(d->>'nationalityId')::uuid; res:=(d->>'residenceId')::uuid; phone:=d->>'mobile';
 IF coalesce(length(d->>'firstName'),0) NOT BETWEEN 1 AND 100 OR length(d->>'lastName')>100 OR length(d->>'occupation')>200 OR length(d->>'sourceOfFunds')>200 OR phone !~ '^[+][1-9][0-9]{7,14}$'
  OR (addr IS NOT NULL AND (res IS NULL OR coalesce(length(addr->>'line1'),0) NOT BETWEEN 1 AND 250 OR coalesce(length(addr->>'city'),0) NOT BETWEEN 1 AND 100 OR length(addr->>'line2')>250 OR length(addr->>'region')>100 OR length(addr->>'postalCode')>20)) THEN RAISE EXCEPTION 'invalid details' USING ERRCODE='22023'; END IF;
 -- The same eligibility the investor's own submission applies.
 IF dob>current_date-interval '18 years' OR (nat IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.countries WHERE id=nat AND is_active)) OR (res IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.countries WHERE id=res AND is_active))
  OR EXISTS(SELECT 1 FROM public.country_restrictions WHERE country_id=res AND restriction_type IN ('registration','all') AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now()) AND revoked_at IS NULL) THEN RAISE EXCEPTION 'kyc_eligibility_failed' USING ERRCODE='23514'; END IF;
 UPDATE public.parties SET first_name=d->>'firstName',last_name=d->>'lastName',date_of_birth=dob,nationality_id=nat,residence_country_id=res,occupation=d->>'occupation',source_of_funds=d->>'sourceOfFunds',version=version+1,updated_at=now() WHERE id=p.id RETURNING * INTO p;
 UPDATE public.party_addresses SET is_active=false,is_primary=false,version=version+1,updated_at=now() WHERE party_id=p.id AND address_type='residential' AND is_primary AND is_active;
 IF addr IS NOT NULL THEN
  INSERT INTO public.party_addresses(party_id,address_type,address_line_1,address_line_2,city,state_region,postal_code,country_id,is_primary) VALUES(p.id,'residential',addr->>'line1',addr->>'line2',addr->>'city',addr->>'region',addr->>'postalCode',res,true);
 END IF;
 UPDATE public.party_contacts SET is_active=false,is_primary=false,version=version+1,updated_at=now() WHERE party_id=p.id AND contact_type='mobile' AND is_primary AND is_active AND value IS DISTINCT FROM phone;
 IF phone IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.party_contacts WHERE party_id=p.id AND contact_type='mobile' AND is_primary AND is_active) THEN
  INSERT INTO public.party_contacts(party_id,contact_type,value,is_primary) VALUES(p.id,'mobile',phone,true);
 END IF;
 INSERT INTO public.investor_kyc_preparers(party_id,actor_id) VALUES(p.id,p_actor) ON CONFLICT DO NOTHING;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','investor.kyc_details_prepared','party',p.id);
 RETURN jsonb_build_object('version',p.version);
END $$;

CREATE FUNCTION public.staff_kyc_upload_evidence(p_actor uuid,p_party uuid,p_type text,p_filename text,p_mime text,p_size bigint,p_hash text,p_storage text,p_key text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE did uuid; vid uuid;
BEGIN
 IF NOT public.staff_holds_permission(p_actor,'application.review') THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF p_type IS NULL OR p_type NOT IN ('photo_id','proof_of_address') OR p_mime IS NULL OR p_mime NOT IN ('application/pdf','image/jpeg','image/png') OR p_filename IS NULL OR length(p_filename) NOT BETWEEN 1 AND 200 OR p_size IS NULL OR p_size NOT BETWEEN 1 AND 5242880 OR p_hash IS NULL OR p_hash !~ '^[0-9a-f]{64}$' OR p_storage IS NULL OR length(btrim(p_storage))=0 OR p_key IS NULL OR length(btrim(p_key))=0 THEN RAISE EXCEPTION 'invalid evidence metadata' USING ERRCODE='22023'; END IF;
 PERFORM 1 FROM public.parties WHERE id=p_party FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF public.kyc_preparation_state(p_party) NOT IN ('first_kyc','renewal') THEN RAISE EXCEPTION 'kyc_preparation_closed' USING ERRCODE='23514'; END IF;
 INSERT INTO public.documents(owner_party_id,document_type,created_by) VALUES(p_party,p_type,p_actor) RETURNING id INTO did;
 INSERT INTO public.document_versions(document_id,revision,original_filename,mime_type,size_bytes,sha256,storage_key,encryption_key_id,scan_status,uploaded_by) VALUES(did,1,p_filename,p_mime,p_size,p_hash,p_storage,p_key,'clean',p_actor) RETURNING id INTO vid;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','document.upload','document_version',vid),(p_actor,'user','investor.kyc_document_uploaded','party',p_party);
 RETURN jsonb_build_object('documentId',did,'documentVersionId',vid,'scanStatus','clean');
END $$;

-- Independent review: whoever prepared a KYC submission cannot check or decide it,
-- the owner included.
CREATE FUNCTION public.kyc_prepared_by(p_user uuid,p_version uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT EXISTS(SELECT 1 FROM public.document_links l JOIN public.document_versions v ON v.id=l.document_version_id WHERE l.application_version_id=p_version AND v.uploaded_by=p_user)
  OR EXISTS(SELECT 1 FROM public.application_versions v JOIN public.applications a ON a.id=v.application_id AND a.application_type='identity_kyc' JOIN public.investor_kyc_preparers x ON x.party_id=a.party_id WHERE v.id=p_version AND x.actor_id=p_user);
$$;

CREATE FUNCTION public.kyc_refuse_preparer_review() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE ver uuid; who uuid;
BEGIN
 IF TG_TABLE_NAME='compliance_checks' THEN ver:=NEW.application_version_id; who:=NEW.reviewed_by;
 ELSE SELECT s.application_version_id INTO ver FROM public.approval_requests r JOIN public.approval_subjects s ON s.id=r.subject_id WHERE r.id=NEW.request_id; who:=NEW.actor_id; END IF;
 IF public.kyc_prepared_by(who,ver) THEN RAISE EXCEPTION 'independent reviewer required' USING ERRCODE='42501'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER kyc_refuse_preparer_decision BEFORE INSERT ON public.approval_actions FOR EACH ROW WHEN (NEW.action IN ('approve','reject','return')) EXECUTE FUNCTION public.kyc_refuse_preparer_review();
CREATE TRIGGER kyc_refuse_preparer_check BEFORE INSERT ON public.compliance_checks FOR EACH ROW EXECUTE FUNCTION public.kyc_refuse_preparer_review();

-- Migration 047 version, plus the preparer exclusion, so nobody is offered or
-- assigned a review they could not complete.
CREATE OR REPLACE FUNCTION public.iam_reviewer_eligible(p_user uuid,p_request uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT EXISTS (
 SELECT 1 FROM public.approval_requests r
 JOIN public.approval_workflow_steps s ON s.id=r.current_step_id
 JOIN public.approval_subjects sub ON sub.id=r.subject_id
 LEFT JOIN public.application_versions av ON av.id=sub.application_version_id
 LEFT JOIN public.listing_versions lv ON lv.id=sub.listing_version_id
 WHERE r.id=p_request AND r.status='pending' AND r.subject_type IN ('identity_kyc','investor_registration','manager_registration','kyc_renewal','listing_review')
 AND public.common_can_review(p_user,s.id)
 AND (NOT s.maker_checker OR (p_user IS DISTINCT FROM r.requested_by AND p_user IS DISTINCT FROM coalesce(av.submitted_by,lv.created_by)))
 AND NOT public.kyc_prepared_by(p_user,av.id)
 AND EXISTS (SELECT 1 FROM public.user_roles ur JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=p_user AND ur.revoked_at IS NULL AND pm.code='application.review')
 AND (r.subject_type<>'listing_review' OR EXISTS (SELECT 1 FROM public.user_roles ur JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=p_user AND ur.revoked_at IS NULL AND pm.code='listing.review'))
 )
$$;

REVOKE ALL ON FUNCTION public.staff_create_investor(uuid,text,text,text),public.kyc_preparation_state(uuid),public.staff_read_kyc_preparation(uuid,uuid),public.staff_save_kyc_details(uuid,uuid,integer,jsonb),public.staff_kyc_upload_evidence(uuid,uuid,text,text,text,bigint,text,text,text),public.kyc_prepared_by(uuid,uuid),public.kyc_refuse_preparer_review() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_create_investor(uuid,text,text,text),public.staff_read_kyc_preparation(uuid,uuid),public.staff_save_kyc_details(uuid,uuid,integer,jsonb),public.staff_kyc_upload_evidence(uuid,uuid,text,text,text,bigint,text,text,text) TO shehnat_api_staff_review;
COMMIT;
