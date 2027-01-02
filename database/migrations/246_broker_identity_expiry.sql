BEGIN;
SET LOCAL search_path=public,pg_catalog;

-- A Deal Broker renews an expired ID through the same commands as an investor
-- (237); only what expiry blocks differs. No listing review may be requested or
-- approved until a renewal is approved. Existing deals and withdrawals continue.
-- As for investors, nothing is blocked until the kyc_renewal workflow is
-- published, so nobody is blocked while a renewal cannot be approved.
-- Guarded at the two points every path goes through.
CREATE FUNCTION public.broker_identity_guard() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE subject uuid;
BEGIN
 IF NOT public.kyc_renewal_enabled() THEN RETURN NEW; END IF;
 IF TG_TABLE_NAME='approval_requests' THEN subject:=NEW.subject_id;
 ELSE SELECT r.subject_id INTO subject FROM public.approval_requests r WHERE r.id=NEW.request_id AND r.subject_type='listing_review';
 END IF;
 IF EXISTS(SELECT 1 FROM public.approval_subjects s JOIN public.listing_versions v ON v.id=s.listing_version_id JOIN public.listings l ON l.id=v.listing_id
  WHERE s.id=subject AND public.party_identity_expiry(l.manager_party_id)<current_date) THEN
  RAISE EXCEPTION 'id_expired' USING ERRCODE='23514';
 END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.broker_identity_guard() FROM PUBLIC;
CREATE TRIGGER broker_identity_guard_request BEFORE INSERT ON approval_requests FOR EACH ROW WHEN (NEW.subject_type='listing_review') EXECUTE FUNCTION public.broker_identity_guard();
CREATE TRIGGER broker_identity_guard_approval BEFORE INSERT ON approval_actions FOR EACH ROW WHEN (NEW.action='approve') EXECUTE FUNCTION public.broker_identity_guard();

-- The broker profile (243) also shows when the approved identity expires and
-- whether that is blocking new listings.
ALTER FUNCTION public.owner_deal_broker_profile(uuid,uuid,text) RENAME TO owner_deal_broker_profile_base;
REVOKE EXECUTE ON FUNCTION public.owner_deal_broker_profile_base(uuid,uuid,text) FROM shehnat_api_staff_review;
CREATE FUNCTION public.owner_deal_broker_profile(p_actor uuid,p_party uuid,p_request text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb; expiry date; expired boolean;
BEGIN
 result:=public.owner_deal_broker_profile_base(p_actor,p_party,p_request);
 expiry:=public.party_identity_expiry(p_party);
 expired:=coalesce(expiry<current_date,false);
 RETURN jsonb_set(result,'{party}',(result->'party')||jsonb_build_object('idExpiryDate',expiry,'idExpired',expired,'idBlocksListings',expired AND public.kyc_renewal_enabled()));
END $$;
REVOKE ALL ON FUNCTION public.owner_deal_broker_profile(uuid,uuid,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.owner_deal_broker_profile(uuid,uuid,text) TO shehnat_api_staff_review;
COMMIT;
