BEGIN;
SET LOCAL search_path=public,pg_catalog;
-- Explicit policy document codes, no fabricated legal text or auto-publication.
CREATE FUNCTION public.kyc_legal_requirements(p_actor uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE docs jsonb;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.parties p ON p.user_id=u.id WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer' AND p.status='active') THEN RAISE EXCEPTION 'customer required' USING ERRCODE='42501'; END IF;
 SELECT coalesce(jsonb_agg(jsonb_build_object('id',d.id,'code',d.code,'revision',d.revision,'locale',d.locale,'title',d.title,'body',d.body,'contentHash',d.content_hash,'accepted',EXISTS(SELECT 1 FROM public.user_consents c WHERE c.user_id=p_actor AND c.legal_document_id=d.id)) ORDER BY d.code),'[]'::jsonb) INTO docs
 FROM public.legal_documents d WHERE d.code IN ('terms_of_service','privacy_notice') AND d.locale='en' AND d.status='published' AND d.effective_from<=now();
 RETURN jsonb_build_object('items',docs,'ready',jsonb_array_length(docs)=2);
END $$;
REVOKE ALL ON FUNCTION public.kyc_legal_requirements(uuid) FROM PUBLIC;
CREATE FUNCTION public.kyc_read_own_profile(p_actor uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE p public.parties%ROWTYPE; addr jsonb; mobile jsonb;
BEGIN
 SELECT pt.* INTO p FROM public.parties pt JOIN public.users u ON u.id=pt.user_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer' AND pt.status='active';
 IF NOT FOUND THEN RAISE EXCEPTION 'customer required' USING ERRCODE='42501'; END IF;
 SELECT jsonb_build_object('line1',a.address_line_1,'line2',a.address_line_2,'city',a.city,'region',a.state_region,'postalCode',a.postal_code,'countryId',a.country_id) INTO addr FROM public.party_addresses a WHERE a.party_id=p.id AND a.address_type='residential' AND a.is_primary AND a.is_active;
 SELECT jsonb_build_object('value',c.value,'verified',c.verified_at IS NOT NULL) INTO mobile FROM public.party_contacts c WHERE c.party_id=p.id AND c.contact_type='mobile' AND c.is_primary AND c.is_active;
 RETURN jsonb_build_object('firstName',p.first_name,'lastName',p.last_name,'displayName',p.display_name,'dateOfBirth',p.date_of_birth,'nationalityId',p.nationality_id,'residenceId',p.residence_country_id,'occupation',p.occupation,'sourceOfFunds',p.source_of_funds,'kycStatus',p.kyc_status,'version',p.version,'address',addr,'mobile',mobile);
END $$;
REVOKE ALL ON FUNCTION public.kyc_read_own_profile(uuid) FROM PUBLIC;
CREATE FUNCTION public.kyc_read_own_application(p_actor uuid,p_application uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE a public.applications%ROWTYPE; r public.approval_requests%ROWTYPE;
BEGIN
 SELECT ap.* INTO a FROM public.applications ap JOIN public.parties p ON p.id=ap.party_id JOIN public.users u ON u.id=p.user_id WHERE ap.id=p_application AND u.id=p_actor AND u.status='active' AND u.account_type='customer' AND p.status='active' AND ap.application_type='identity_kyc';
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT ar.* INTO r FROM public.application_versions v JOIN public.approval_subjects s ON s.application_version_id=v.id JOIN public.approval_requests ar ON ar.subject_id=s.id WHERE v.application_id=a.id AND v.revision=a.current_revision;
 RETURN jsonb_build_object('id',a.id,'status',a.status,'version',a.version,'revision',a.current_revision,'decisionReason',a.decision_reason,'submittedAt',a.submitted_at,'approvalStatus',r.status);
END $$;
REVOKE ALL ON FUNCTION public.kyc_read_own_application(uuid,uuid) FROM PUBLIC;
-- Atomic extended submission delegates immutable revision, evidence and approval
-- creation to the existing command (including BE-03 changes when merged).
CREATE FUNCTION public.kyc_submit_complete(p_actor uuid,p_application uuid,p_version integer,p_dob date,p_nationality uuid,p_residence uuid,p_occupation text,p_source text,p_docs uuid[],p_ack boolean,p_snapshot bytea,p_key text,p_hash text,p_first text,p_last text,p_mobile text,p_address jsonb,p_legal uuid[],p_request text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pid uuid; result jsonb; required_ids uuid[]; docid uuid; changed_count integer;
BEGIN
 IF p_first IS NULL OR length(btrim(p_first)) NOT BETWEEN 1 AND 100 OR p_last IS NULL OR length(btrim(p_last)) NOT BETWEEN 1 AND 100 OR p_mobile IS NULL OR p_mobile !~ '^[+][1-9][0-9]{7,14}$' OR jsonb_typeof(p_address) IS DISTINCT FROM 'object' OR coalesce(length(btrim(p_address->>'line1')),0) NOT BETWEEN 1 AND 250 OR coalesce(length(btrim(p_address->>'city')),0) NOT BETWEEN 1 AND 100 OR length(p_address->>'line2')>250 OR length(p_address->>'region')>100 OR length(p_address->>'postalCode')>20 OR p_legal IS NULL OR cardinality(p_legal)<>2 OR length(btrim(coalesce(p_request,''))) NOT BETWEEN 1 AND 200 THEN RAISE EXCEPTION 'invalid_profile' USING ERRCODE='22023'; END IF;
 SELECT p.id INTO pid FROM public.parties p JOIN public.users u ON u.id=p.user_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer' AND p.status='active';
 IF NOT FOUND THEN RAISE EXCEPTION 'customer required' USING ERRCODE='42501'; END IF;
 -- Lock legal documents before accepting; exact current English revisions required.
 PERFORM d.id FROM public.legal_documents d WHERE d.code IN ('terms_of_service','privacy_notice') AND d.locale='en' AND d.status='published' AND d.effective_from<=now() ORDER BY d.id FOR SHARE;
 SELECT array_agg(d.id ORDER BY d.id) INTO required_ids FROM public.legal_documents d WHERE d.code IN ('terms_of_service','privacy_notice') AND d.locale='en' AND d.status='published' AND d.effective_from<=now();
 IF coalesce(cardinality(required_ids),0)<>2 THEN RAISE EXCEPTION 'legal_documents_unavailable' USING ERRCODE='P0001'; END IF;
 IF NOT (required_ids @> p_legal AND p_legal @> required_ids) THEN RAISE EXCEPTION 'legal_version_changed' USING ERRCODE='40001'; END IF;
 -- The delegated command locks application then party, validates ownership,
 -- country, evidence and state. All following writes roll back on any failure.
 result:=public.kyc_submit_identity(p_actor,p_application,p_version,p_dob,p_nationality,p_residence,p_occupation,p_source,p_docs,p_ack,p_snapshot,p_key,p_hash);
 UPDATE public.parties SET first_name=btrim(p_first),last_name=btrim(p_last) WHERE id=pid;
 -- Keep historical addresses and mobile values, never carry phone verification
 -- onto a new number. Only the immutable submission is used for review.
 UPDATE public.party_addresses SET is_active=false,is_primary=false,version=version+1,updated_at=now() WHERE party_id=pid AND address_type='residential' AND is_primary AND is_active;
 INSERT INTO public.party_addresses(party_id,address_type,address_line_1,address_line_2,city,state_region,postal_code,country_id,is_primary) VALUES(pid,'residential',btrim(p_address->>'line1'),nullif(btrim(p_address->>'line2'),''),btrim(p_address->>'city'),nullif(btrim(p_address->>'region'),''),nullif(btrim(p_address->>'postalCode'),''),p_residence,true);
 UPDATE public.party_contacts SET is_active=false,is_primary=false,version=version+1,updated_at=now() WHERE party_id=pid AND contact_type='mobile' AND is_primary AND is_active AND value<>p_mobile;
 IF NOT EXISTS(SELECT 1 FROM public.party_contacts WHERE party_id=pid AND contact_type='mobile' AND is_primary AND is_active AND value=p_mobile) THEN
 INSERT INTO public.party_contacts(party_id,contact_type,value,is_primary) VALUES(pid,'mobile',p_mobile,true);
 END IF;
 FOREACH docid IN ARRAY required_ids LOOP
 INSERT INTO public.user_consents(user_id,legal_document_id,request_id) VALUES(p_actor,docid,p_request) ON CONFLICT(user_id,legal_document_id) DO NOTHING;
 GET DIAGNOSTICS changed_count=ROW_COUNT;
 IF changed_count=1 THEN INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id) VALUES(p_actor,'user','legal.accept','legal_document',docid,p_request); END IF;
 END LOOP;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id) VALUES(p_actor,'user','kyc.profile_submitted','party',pid,p_request);
 RETURN result;
END $$;
REVOKE ALL ON FUNCTION public.kyc_submit_complete(uuid,uuid,integer,date,uuid,uuid,text,text,uuid[],boolean,bytea,text,text,text,text,text,jsonb,uuid[],text) FROM PUBLIC;
-- Revoke legacy entry point so the restricted service cannot bypass new checks.
REVOKE EXECUTE ON FUNCTION public.kyc_submit_identity(uuid,uuid,integer,date,uuid,uuid,text,text,uuid[],boolean,bytea,text,text) FROM shehnat_api_onboarding;
GRANT EXECUTE ON FUNCTION public.kyc_legal_requirements(uuid),public.kyc_read_own_profile(uuid),public.kyc_read_own_application(uuid,uuid),public.kyc_submit_complete(uuid,uuid,integer,date,uuid,uuid,text,text,uuid[],boolean,bytea,text,text,text,text,text,jsonb,uuid[],text) TO shehnat_api_onboarding;
COMMIT;
