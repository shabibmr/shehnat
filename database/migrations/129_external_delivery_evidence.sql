BEGIN;
-- Provisional. Store explicit consent evidence and recovery observations only.
-- No provider queue claim, external send, consent inference, or runtime grants.
CREATE TABLE public.external_notification_consent_events(
 id uuid PRIMARY KEY DEFAULT uuidv7(),
 user_id uuid NOT NULL REFERENCES public.users(id),
 channel text NOT NULL CHECK(channel IN ('email','push')),
 destination_ref_hash text NOT NULL CHECK(destination_ref_hash ~ '^[0-9a-f]{64}$'),
 revision integer NOT NULL CHECK(revision>0),
 consent_granted boolean NOT NULL,
 evidence_ref text NOT NULL CHECK(length(btrim(evidence_ref)) BETWEEN 1 AND 200),
 recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 UNIQUE(user_id,channel,revision)
);
CREATE TABLE public.external_notification_delivery_observations(
 id uuid PRIMARY KEY DEFAULT uuidv7(),
 notification_id uuid NOT NULL REFERENCES public.notifications(id),
 observation_key uuid NOT NULL,
 destination_ref_hash text NOT NULL CHECK(destination_ref_hash ~ '^[0-9a-f]{64}$'),
 outcome text NOT NULL CHECK(outcome IN ('accepted','definitely_not_accepted','unknown')),
 provider_reference text CHECK(provider_reference ~ '^[A-Za-z0-9:_.-]{1,200}$'),
 recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 UNIQUE(notification_id,observation_key),
 CHECK((outcome='accepted')=(provider_reference IS NOT NULL))
);
ALTER TABLE public.external_notification_consent_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.external_notification_delivery_observations ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.external_notification_consent_events,public.external_notification_delivery_observations FROM PUBLIC;
CREATE TRIGGER immutable_external_consent BEFORE UPDATE OR DELETE ON public.external_notification_consent_events FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_external_delivery_observation BEFORE UPDATE OR DELETE ON public.external_notification_delivery_observations FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE FUNCTION public.external_notification_recovery_context(p_notification uuid,p_destination_hash text) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE n public.notifications%ROWTYPE; c public.external_notification_consent_events%ROWTYPE; accepted boolean; observed boolean;
BEGIN
 IF p_destination_hash IS NULL OR p_destination_hash !~ '^[0-9a-f]{64}$' THEN RAISE EXCEPTION 'invalid destination identity' USING ERRCODE='22023'; END IF;
 SELECT * INTO n FROM public.notifications WHERE id=p_notification AND channel IN ('email','push');
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO c FROM public.external_notification_consent_events WHERE user_id=n.recipient_user_id AND channel=n.channel ORDER BY revision DESC LIMIT 1;
 SELECT EXISTS(SELECT 1 FROM public.external_notification_delivery_observations WHERE notification_id=n.id AND outcome='accepted'),
 EXISTS(SELECT 1 FROM public.external_notification_delivery_observations WHERE notification_id=n.id) INTO accepted,observed;
 RETURN jsonb_build_object('notificationId',n.id,'channel',n.channel,
 'consentRecorded',coalesce(c.consent_granted AND c.destination_ref_hash=p_destination_hash,false) AND EXISTS(SELECT 1 FROM public.users WHERE id=n.recipient_user_id AND status='active'),
 'acceptedObservationExists',accepted,'hasObservations',observed,'providerLookupRequired',true,'externalDeliveryEnabled',false);
END $$;
REVOKE ALL ON FUNCTION public.external_notification_recovery_context(uuid,text) FROM PUBLIC;
-- Observations are operator evidence, never authoritative proof or permission to resend.
-- No consent ingestion API or processing role pending provider/privacy approval.
COMMIT;
