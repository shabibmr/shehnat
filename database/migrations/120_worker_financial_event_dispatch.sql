BEGIN;
-- Existing event families only. No new financial commands, external delivery or monetary payloads.
CREATE FUNCTION public.outbox_claim_financial_notice(p_lease_seconds integer)
RETURNS TABLE(id uuid,lease_token uuid)
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF p_lease_seconds IS NULL OR p_lease_seconds NOT BETWEEN 10 AND 300 THEN RAISE EXCEPTION 'invalid lease' USING ERRCODE='22023'; END IF;
 WITH exhausted AS (
 SELECT e.id FROM public.outbox_events e WHERE ((e.aggregate_type='listing' AND e.event_type IN ('listing.funded','listing.withdrawn')) OR (e.aggregate_type='expense_overrun' AND e.event_type IN ('overrun.approve','overrun.reject','overrun.cancel','overrun.execute')) OR (e.aggregate_type='sale_proceeds_utilization' AND e.event_type IN ('proceeds.approve','proceeds.reject','proceeds.cancel','proceeds.consumed'))) AND e.status='processing' AND e.lease_until<=clock_timestamp() AND e.attempt_count>=8 ORDER BY e.id LIMIT 20 FOR UPDATE SKIP LOCKED
 ) UPDATE public.outbox_events e SET status='dead',lease_until=NULL,lease_token=NULL,last_error_code='lease_exhausted' FROM exhausted x WHERE e.id=x.id;
 RETURN QUERY WITH candidate AS (
 SELECT e.id FROM public.outbox_events e WHERE ((e.aggregate_type='listing' AND e.event_type IN ('listing.funded','listing.withdrawn')) OR (e.aggregate_type='expense_overrun' AND e.event_type IN ('overrun.approve','overrun.reject','overrun.cancel','overrun.execute')) OR (e.aggregate_type='sale_proceeds_utilization' AND e.event_type IN ('proceeds.approve','proceeds.reject','proceeds.cancel','proceeds.consumed'))) AND e.attempt_count<8 AND ((e.status IN ('pending','failed') AND e.available_at<=clock_timestamp()) OR (e.status='processing' AND e.lease_until<=clock_timestamp())) ORDER BY e.available_at,e.id LIMIT 1 FOR UPDATE SKIP LOCKED
 ) UPDATE public.outbox_events e SET status='processing',attempt_count=e.attempt_count+1,lease_token=uuidv7(),lease_until=clock_timestamp()+make_interval(secs=>p_lease_seconds)
 FROM candidate x WHERE e.id=x.id RETURNING e.id,e.lease_token;
END $$;
CREATE FUNCTION public.outbox_dispatch_financial_notice(p_id uuid,p_token uuid) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE e public.outbox_events%ROWTYPE; recipient uuid; lid uuid; cid uuid; rev integer; current_rev integer; notice_key text; body jsonb; n public.notifications%ROWTYPE;
BEGIN
 SELECT * INTO e FROM public.outbox_events WHERE id=p_id AND status='processing' AND lease_token=p_token AND lease_until>clock_timestamp() FOR UPDATE;
 IF NOT FOUND THEN RETURN false; END IF;
 IF e.aggregate_type='listing' AND e.event_type='listing.funded' THEN
  BEGIN cid:=(e.payload->>'contributionId')::uuid; EXCEPTION WHEN invalid_text_representation THEN RETURN false; END;
  IF cid IS NULL OR e.dedupe_key IS DISTINCT FROM 'contribution:'||cid::text THEN RETURN false; END IF;
  -- Contribution notice only to its own participant; treasury contribution has no customer recipient.
  SELECT c.listing_id,p.user_id INTO lid,recipient FROM public.contributions c JOIN public.parties p ON p.id=c.party_id WHERE c.id=cid AND c.listing_id=e.aggregate_id AND c.source IN ('investor','manager');
 ELSIF e.aggregate_type='listing' AND e.event_type='listing.withdrawn' THEN
  IF e.dedupe_key IS DISTINCT FROM 'listing:'||e.aggregate_id::text||':withdrawn' THEN RETURN false; END IF;
  SELECT l.id,p.user_id INTO lid,recipient FROM public.listings l JOIN public.parties p ON p.id=l.manager_party_id WHERE l.id=e.aggregate_id;
 ELSIF (e.aggregate_type='expense_overrun' AND e.event_type IN ('overrun.approve','overrun.reject','overrun.cancel','overrun.execute')) OR (e.aggregate_type='sale_proceeds_utilization' AND e.event_type IN ('proceeds.approve','proceeds.reject','proceeds.cancel','proceeds.consumed')) THEN
  IF split_part(e.dedupe_key,':',3)!~'^[1-9][0-9]{0,8}$' THEN RETURN false; END IF;
  rev:=split_part(e.dedupe_key,':',3)::integer;
  IF e.aggregate_type='expense_overrun' THEN
   IF e.dedupe_key IS DISTINCT FROM 'overrun:'||e.aggregate_id::text||':'||rev THEN RETURN false; END IF;
   SELECT l.id,p.user_id,o.version INTO lid,recipient,current_rev FROM public.expense_overrun_requests o JOIN public.listings l ON l.id=o.listing_id JOIN public.parties p ON p.id=l.manager_party_id WHERE o.id=e.aggregate_id;
  ELSE
   IF e.dedupe_key IS DISTINCT FROM 'proceeds:'||e.aggregate_id::text||':'||rev THEN RETURN false; END IF;
   SELECT l.id,p.user_id,u.version INTO lid,recipient,current_rev FROM public.sale_proceeds_utilizations u JOIN public.shipment_expenses x ON x.id=u.target_expense_id JOIN public.shipments s ON s.id=x.shipment_id JOIN public.listing_versions v ON v.id=s.listing_version_id JOIN public.listings l ON l.id=v.listing_id JOIN public.parties p ON p.id=l.manager_party_id WHERE u.id=e.aggregate_id;
  END IF;
  IF current_rev IS NULL OR rev>current_rev THEN RETURN false; END IF;
 ELSE RETURN false; END IF;
 IF recipient IS NULL OR lid IS NULL OR NOT EXISTS(SELECT 1 FROM public.users WHERE id=recipient AND status='active' AND account_type='customer') THEN RETURN false; END IF;
 -- Historical event notice, deliberately omit mutable status, exact amount, counterparty and reason.
 body:=jsonb_build_object('entityId',e.aggregate_id,'listingId',lid,'eventId',e.id);
 notice_key:='outbox-financial:'||e.id::text;
 INSERT INTO public.notifications(recipient_user_id,channel,template_code,payload,dedupe_key,status,delivered_at) VALUES(recipient,'in_app',e.event_type,body,notice_key,'delivered',clock_timestamp()) ON CONFLICT(dedupe_key) DO NOTHING;
 SELECT * INTO n FROM public.notifications WHERE dedupe_key=notice_key;
 IF NOT FOUND OR n.recipient_user_id<>recipient OR n.channel<>'in_app' OR n.template_code<>e.event_type OR n.status<>'delivered' OR n.payload IS DISTINCT FROM body THEN RAISE EXCEPTION 'notification identity conflict' USING ERRCODE='23514'; END IF;
 IF NOT public.outbox_finish(p_id,p_token,true,NULL) THEN RAISE EXCEPTION 'lease expired during dispatch' USING ERRCODE='40001'; END IF;
 RETURN true;
END $$;
REVOKE ALL ON FUNCTION public.outbox_claim_financial_notice(integer),public.outbox_dispatch_financial_notice(uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.outbox_claim_financial_notice(integer),public.outbox_dispatch_financial_notice(uuid,uuid) TO shehnat_outbox_worker;
COMMIT;
