BEGIN;
SET LOCAL search_path=public,pg_catalog;
-- Typed links for immutable listing and settlement versions. Approval execution remains gated.
ALTER TABLE approval_subjects ADD COLUMN listing_version_id uuid UNIQUE REFERENCES listing_versions(id);
ALTER TABLE approval_subjects ADD COLUMN settlement_version_id uuid UNIQUE REFERENCES settlement_versions(id);
ALTER TABLE approval_subjects ALTER COLUMN application_version_id DROP NOT NULL;
ALTER TABLE approval_subjects DROP CONSTRAINT approval_subjects_subject_type_check;
ALTER TABLE approval_subjects ADD CONSTRAINT approval_subject_typed CHECK (
 (subject_type IN ('identity_kyc','investor_registration','manager_registration','kyc_renewal') AND application_version_id IS NOT NULL AND listing_version_id IS NULL AND settlement_version_id IS NULL)
 OR (subject_type='listing_review' AND listing_version_id IS NOT NULL AND application_version_id IS NULL AND settlement_version_id IS NULL)
 OR (subject_type='settlement_review' AND settlement_version_id IS NOT NULL AND application_version_id IS NULL AND listing_version_id IS NULL));
CREATE OR REPLACE FUNCTION common_guard_subject() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE t text;
BEGIN
 IF NEW.subject_type IN ('listing_review','settlement_review') THEN RETURN NEW; END IF;
 SELECT a.application_type INTO t FROM applications a JOIN application_versions v ON v.application_id=a.id WHERE v.id=NEW.application_version_id;
 IF t IS DISTINCT FROM NEW.subject_type THEN RAISE EXCEPTION 'subject type mismatch'; END IF;
 RETURN NEW;
END $$;
-- Workflow subject allowlist remains onboarding-only; no new request can execute.
ALTER TABLE document_links ADD COLUMN listing_version_id uuid REFERENCES listing_versions(id);
ALTER TABLE document_links ALTER COLUMN application_version_id DROP NOT NULL;
ALTER TABLE document_links ADD CONSTRAINT document_link_exactly_one CHECK(num_nonnulls(application_version_id,listing_version_id)=1);
CREATE UNIQUE INDEX uq_listing_document_link ON document_links(listing_version_id,purpose,document_version_id) WHERE listing_version_id IS NOT NULL;
CREATE OR REPLACE FUNCTION common_guard_document_link() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE a applications%ROWTYPE; v application_versions%ROWTYPE; owner_party uuid; scan text; l listings%ROWTYPE; lv listing_versions%ROWTYPE;
BEGIN
 SELECT d.owner_party_id,dv.scan_status INTO owner_party,scan FROM document_versions dv JOIN documents d ON d.id=dv.document_id WHERE dv.id=NEW.document_version_id AND d.status='active';
 IF scan IS DISTINCT FROM 'clean' THEN RAISE EXCEPTION 'document scan mismatch'; END IF;
 IF NEW.listing_version_id IS NOT NULL THEN
   SELECT * INTO lv FROM listing_versions WHERE id=NEW.listing_version_id;
   SELECT * INTO l FROM listings WHERE id=lv.listing_id FOR UPDATE;
   IF l.status IS DISTINCT FROM 'draft' OR l.current_revision IS DISTINCT FROM lv.revision OR owner_party IS DISTINCT FROM l.manager_party_id THEN RAISE EXCEPTION 'listing evidence not current draft or wrong owner'; END IF;
   RETURN NEW;
 END IF;
 SELECT * INTO v FROM application_versions WHERE id=NEW.application_version_id;
 SELECT * INTO a FROM applications WHERE id=v.application_id FOR UPDATE;
 IF owner_party IS DISTINCT FROM a.party_id THEN RAISE EXCEPTION 'document ownership mismatch'; END IF;
 IF EXISTS(SELECT 1 FROM approval_subjects sub JOIN approval_requests req ON req.subject_id=sub.id WHERE sub.application_version_id=v.id) THEN RAISE EXCEPTION 'submitted evidence is frozen'; END IF;
 RETURN NEW;
END $$;

-- Trusted draft submission command, no financial activation.
CREATE FUNCTION trade_submit_draft(p_listing uuid,p_actor uuid,p_expected_version integer)
RETURNS integer LANGUAGE plpgsql SET search_path=pg_catalog,public AS $$
DECLARE l public.listings%ROWTYPE; p public.parties%ROWTYPE; lim bigint; exposure numeric; target bigint;
BEGIN
 SELECT * INTO l FROM public.listings WHERE id=p_listing;
 IF NOT FOUND THEN RAISE EXCEPTION 'listing not found'; END IF;
 SELECT * INTO p FROM public.parties WHERE id=l.manager_party_id FOR UPDATE;
 SELECT * INTO l FROM public.listings WHERE id=p_listing FOR UPDATE;
 IF l.status<>'draft' OR l.version<>p_expected_version THEN RAISE EXCEPTION 'stale draft'; END IF;
 IF p.user_id IS DISTINCT FROM p_actor OR p.status<>'active' OR p.kyc_status<>'approved' OR NOT EXISTS(SELECT 1 FROM public.users WHERE id=p_actor AND status='active') OR NOT EXISTS(SELECT 1 FROM public.party_roles WHERE party_id=p.id AND role_code='manager' AND status='active') THEN RAISE EXCEPTION 'manager not eligible'; END IF;
 IF EXISTS(SELECT 1 FROM public.party_restrictions WHERE party_id=p.id AND restriction_type IN ('listing_block','account_suspension') AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now()) AND released_at IS NULL) THEN RAISE EXCEPTION 'manager restricted'; END IF;
 SELECT exposure_limit INTO lim FROM public.manager_profiles WHERE party_id=p.id;
 IF lim IS NULL THEN SELECT (value #>> '{}')::bigint INTO lim FROM public.system_settings WHERE key='manager.default_exposure_limit'; END IF;
 IF lim IS NULL THEN RAISE EXCEPTION 'exposure limit not configured'; END IF;
 SELECT funding_target_cents INTO target FROM public.listing_versions WHERE listing_id=l.id AND revision=l.current_revision;
 IF target IS NULL THEN RAISE EXCEPTION 'missing listing version'; END IF;
 SELECT coalesce(sum(v.funding_target_cents),0) INTO exposure FROM public.listings x JOIN public.listing_versions v ON v.listing_id=x.id AND v.revision=x.current_revision WHERE x.manager_party_id=p.id AND x.id<>l.id AND x.status IN ('in_review','awaiting_terms','approved','live');
 IF exposure+target>lim THEN RAISE EXCEPTION 'exposure limit exceeded'; END IF;
 IF EXISTS(SELECT 1 FROM public.listing_versions v JOIN public.country_restrictions c ON (c.country_id=v.origin_country_id AND c.restriction_type IN ('shipment_origin','all') OR c.country_id=v.destination_country_id AND c.restriction_type IN ('shipment_destination','all')) WHERE v.listing_id=l.id AND v.revision=l.current_revision AND c.effective_from<=now() AND (c.effective_to IS NULL OR c.effective_to>now()) AND c.revoked_at IS NULL) THEN RAISE EXCEPTION 'restricted shipment country'; END IF;
 UPDATE public.listings SET status='in_review',version=version+1 WHERE id=l.id RETURNING version INTO p_expected_version;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','listing.submit','listing',l.id);
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,payload) VALUES('listing.submitted','listing',l.id,'listing:'||l.id||':submitted:'||l.current_revision,jsonb_build_object('revision',l.current_revision));
 RETURN p_expected_version;
END $$;
REVOKE ALL ON FUNCTION trade_submit_draft(uuid,uuid,integer) FROM PUBLIC;
COMMIT;
