BEGIN;
SET LOCAL search_path=public,pg_catalog;
-- Validate the current immutable revision immediately before final approval.
-- A separate BEFORE trigger on the listing transition leaves shared approval
-- processing and treasury funding logic unchanged.
CREATE FUNCTION trade_revalidate_final_approval() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public AS $$
DECLARE v public.listing_versions%ROWTYPE; lim bigint; exposure numeric;
BEGIN
 IF NEW.status<>'approved' OR OLD.status='approved' THEN RETURN NEW; END IF;
 SELECT * INTO STRICT v FROM public.listing_versions WHERE id=NEW.approved_version_id AND listing_id=NEW.id AND revision=NEW.current_revision;
 -- Do not wait on a manager lock while holding the listing lock: submission
 -- takes these locks in reverse order. A conflicting approval must retry.
 PERFORM 1 FROM public.parties WHERE id=NEW.manager_party_id FOR UPDATE NOWAIT;
 SELECT exposure_limit INTO lim FROM public.manager_profiles WHERE party_id=NEW.manager_party_id FOR UPDATE NOWAIT;
 IF lim IS NULL THEN RAISE EXCEPTION 'manager exposure limit not configured'; END IF;
 PERFORM 1 FROM public.users u JOIN public.parties p ON p.user_id=u.id WHERE p.id=NEW.manager_party_id FOR SHARE OF u NOWAIT;
 PERFORM 1 FROM public.party_roles WHERE party_id=NEW.manager_party_id AND role_code='manager' FOR SHARE NOWAIT;
 PERFORM 1 FROM public.countries WHERE id IN (v.origin_country_id,v.destination_country_id) ORDER BY id FOR SHARE NOWAIT;
 PERFORM 1 FROM public.financial_rule_versions WHERE id=v.financial_rule_version_id FOR SHARE NOWAIT;
 IF NOT EXISTS(SELECT 1 FROM public.parties p JOIN public.users u ON u.id=p.user_id JOIN public.party_roles r ON r.party_id=p.id AND r.role_code='manager' AND r.status='active' WHERE p.id=NEW.manager_party_id AND p.status='active' AND p.kyc_status='approved' AND u.status='active') THEN RAISE EXCEPTION 'manager no longer eligible'; END IF;
 IF EXISTS(SELECT 1 FROM public.party_restrictions WHERE party_id=NEW.manager_party_id AND restriction_type IN ('listing_block','account_suspension') AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now()) AND released_at IS NULL) THEN RAISE EXCEPTION 'manager restricted'; END IF;
 SELECT coalesce(sum(xv.funding_target_cents),0) INTO exposure FROM public.listings x JOIN public.listing_versions xv ON xv.listing_id=x.id AND xv.revision=x.current_revision WHERE x.manager_party_id=NEW.manager_party_id AND x.id<>NEW.id AND x.status IN ('in_review','awaiting_terms','approved','live');
 IF exposure+v.funding_target_cents>lim THEN RAISE EXCEPTION 'manager exposure limit exceeded at approval'; END IF;
 IF (SELECT count(*) FROM public.countries WHERE id IN (v.origin_country_id,v.destination_country_id) AND is_active)<>2 THEN RAISE EXCEPTION 'inactive shipment country'; END IF;
 IF EXISTS(SELECT 1 FROM public.country_restrictions c WHERE ((c.country_id=v.origin_country_id AND c.restriction_type IN ('shipment_origin','all')) OR (c.country_id=v.destination_country_id AND c.restriction_type IN ('shipment_destination','all'))) AND c.effective_from<=now() AND (c.effective_to IS NULL OR c.effective_to>now()) AND c.revoked_at IS NULL) THEN RAISE EXCEPTION 'restricted shipment country'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.financial_rule_versions WHERE id=v.financial_rule_version_id AND status='approved' AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now())) THEN RAISE EXCEPTION 'approved effective financial rules required'; END IF;
 IF (SELECT outcome FROM public.listing_market_assessments WHERE listing_version_id=v.id ORDER BY created_at DESC,id DESC LIMIT 1) IS DISTINCT FROM 'acceptable' THEN RAISE EXCEPTION 'acceptable market assessment required'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER revalidate_final_listing_approval BEFORE UPDATE OF status ON listings FOR EACH ROW EXECUTE FUNCTION trade_revalidate_final_approval();
COMMIT;
