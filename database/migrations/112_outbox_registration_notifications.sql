BEGIN;
-- Proposed 076. Reuse the notification identity already authored by migrations 023/024/041.
-- Only reconcile a real existing delivered notification; do not invent delivery policy.
CREATE FUNCTION public.outbox_confirm_registration_notification(p_id uuid,p_token uuid) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE e public.outbox_events%ROWTYPE; notification_key text; recipient uuid; prefix text; version_id uuid;
BEGIN
 SELECT * INTO e FROM public.outbox_events WHERE id=p_id AND status='processing' AND lease_token=p_token AND lease_until>clock_timestamp() FOR UPDATE;
 IF NOT FOUND THEN RETURN false; END IF;
 IF e.aggregate_type<>'application' OR e.event_type NOT IN ('kyc.approved','kyc.rejected','kyc.returned','manager.approved','manager.rejected','manager.returned','registration.reopened') THEN RETURN false; END IF;
 SELECT p.user_id INTO recipient FROM public.applications a JOIN public.parties p ON p.id=a.party_id WHERE a.id=e.aggregate_id;
 IF recipient IS NULL THEN RETURN false; END IF;
 IF e.event_type='registration.reopened' THEN
  IF e.dedupe_key !~ ('^registration:'||e.aggregate_id::text||':reopen:[0-9]+$') THEN RETURN false; END IF;
  notification_key:=e.dedupe_key;
 ELSE
  prefix:=split_part(e.event_type,'.',1);
  IF split_part(e.dedupe_key,':',1)<>prefix OR split_part(e.dedupe_key,':',3)<>split_part(e.event_type,'.',2) OR split_part(e.dedupe_key,':',4)<>'' OR split_part(e.dedupe_key,':',2)!~'^[0-9a-f-]{36}$' THEN RETURN false; END IF;
  BEGIN version_id:=split_part(e.dedupe_key,':',2)::uuid; EXCEPTION WHEN invalid_text_representation THEN RETURN false; END;
  IF NOT EXISTS(SELECT 1 FROM public.application_versions v WHERE v.id=version_id AND v.application_id=e.aggregate_id) THEN RETURN false; END IF;
  notification_key:=prefix||':'||version_id::text||':notification';
 END IF;
 IF NOT EXISTS(SELECT 1 FROM public.notifications n WHERE n.dedupe_key=notification_key AND n.recipient_user_id=recipient AND n.channel='in_app' AND n.template_code=e.event_type AND n.status='delivered' AND n.delivered_at IS NOT NULL) THEN RETURN false; END IF;
 RETURN public.outbox_finish(p_id,p_token,true,NULL);
END $$;
REVOKE ALL ON FUNCTION public.outbox_confirm_registration_notification(uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.outbox_confirm_registration_notification(uuid,uuid) TO shehnat_outbox_worker;
COMMIT;
