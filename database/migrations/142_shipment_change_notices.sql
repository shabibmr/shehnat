BEGIN;
-- Candidate 142: in-app operational notices only; no provider or financial activation.
CREATE FUNCTION public.emit_shipment_change_notice() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE event_name text;
BEGIN
 -- Only a committed applied overlay or operational delay event; no loss/recovery/payment policy.
 IF NEW.amendment_id IS NOT NULL AND EXISTS(SELECT 1 FROM public.shipment_amendment_requests a WHERE a.change_id=NEW.amendment_id AND a.status='applied' AND a.version=NEW.version) THEN
  event_name:='shipment.amendment_applied';
 ELSIF NEW.incident_id IS NOT NULL AND EXISTS(SELECT 1 FROM public.shipment_incident_reports i WHERE i.id=NEW.incident_id AND i.incident_kind='delay' AND i.version=NEW.version) THEN
  event_name:=CASE NEW.action WHEN 'report' THEN 'shipment.delay_reported' WHEN 'resolve' THEN 'shipment.delay_resolved' END;
 END IF;
 IF event_name IS NULL THEN RETURN NEW; END IF;
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,payload)
 VALUES(event_name,'shipment_change_event',NEW.id,'domain-notice:shipment_change_event:'||NEW.id::text||':'||NEW.version,jsonb_build_object('version',NEW.version));
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.emit_shipment_change_notice() FROM PUBLIC;
CREATE TRIGGER domain_notice_shipment_change AFTER INSERT ON public.shipment_change_events FOR EACH ROW EXECUTE FUNCTION public.emit_shipment_change_notice();
CREATE OR REPLACE FUNCTION public.outbox_claim_domain_notice(p_lease_seconds integer)
RETURNS TABLE(id uuid,lease_token uuid)
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF p_lease_seconds IS NULL OR p_lease_seconds NOT BETWEEN 10 AND 300 THEN RAISE EXCEPTION 'invalid lease' USING ERRCODE='22023'; END IF;
 WITH exhausted AS (SELECT e.id FROM public.outbox_events e WHERE ((e.aggregate_type='shipment_execution_history' AND e.event_type IN ('shipment.activate','shipment.start','shipment.complete','shipment.verify')) OR (e.aggregate_type='shipment_expense' AND e.event_type IN ('expense.proposed','expense.approved','expense.rejected','expense.closed')) OR (e.aggregate_type='withdrawal' AND e.event_type IN ('withdrawal.pending','withdrawal.review','withdrawal.approved','withdrawal.rejected')) OR (e.aggregate_type='contribution_refund' AND e.event_type='contribution.refunded') OR (e.aggregate_type='shipment_change_event' AND e.event_type IN ('shipment.amendment_applied','shipment.delay_reported','shipment.delay_resolved'))) AND e.status='processing' AND e.lease_until<=clock_timestamp() AND e.attempt_count>=8 ORDER BY e.id LIMIT 20 FOR UPDATE SKIP LOCKED)
 UPDATE public.outbox_events e SET status='dead',lease_until=NULL,lease_token=NULL,last_error_code='lease_exhausted' FROM exhausted x WHERE e.id=x.id;
 RETURN QUERY WITH candidate AS (SELECT e.id FROM public.outbox_events e WHERE ((e.aggregate_type='shipment_execution_history' AND e.event_type IN ('shipment.activate','shipment.start','shipment.complete','shipment.verify')) OR (e.aggregate_type='shipment_expense' AND e.event_type IN ('expense.proposed','expense.approved','expense.rejected','expense.closed')) OR (e.aggregate_type='withdrawal' AND e.event_type IN ('withdrawal.pending','withdrawal.review','withdrawal.approved','withdrawal.rejected')) OR (e.aggregate_type='contribution_refund' AND e.event_type='contribution.refunded') OR (e.aggregate_type='shipment_change_event' AND e.event_type IN ('shipment.amendment_applied','shipment.delay_reported','shipment.delay_resolved'))) AND e.attempt_count<8 AND ((e.status IN ('pending','failed') AND e.available_at<=clock_timestamp()) OR (e.status='processing' AND e.lease_until<=clock_timestamp())) ORDER BY e.available_at,e.id LIMIT 1 FOR UPDATE SKIP LOCKED)
 UPDATE public.outbox_events e SET status='processing',attempt_count=e.attempt_count+1,lease_token=uuidv7(),lease_until=clock_timestamp()+make_interval(secs=>p_lease_seconds) FROM candidate x WHERE e.id=x.id RETURNING e.id,e.lease_token;
END $$;
CREATE OR REPLACE FUNCTION public.outbox_dispatch_domain_notice(p_id uuid,p_token uuid) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE e public.outbox_events%ROWTYPE; recipient uuid; rev integer; current_rev integer; expected_event text; body jsonb; k text; n public.notifications%ROWTYPE;
BEGIN
 SELECT * INTO e FROM public.outbox_events WHERE id=p_id AND status='processing' AND lease_token=p_token AND lease_until>clock_timestamp() FOR UPDATE;
 IF NOT FOUND THEN RETURN false; END IF;
 IF coalesce(e.payload->>'version','') !~ '^[1-9][0-9]{0,8}$' THEN RETURN false; END IF;
 rev:=(e.payload->>'version')::integer;
 IF e.dedupe_key IS DISTINCT FROM 'domain-notice:'||e.aggregate_type||':'||e.aggregate_id::text||':'||rev THEN RETURN false; END IF;
 IF e.aggregate_type='shipment_execution_history' AND e.event_type IN ('shipment.activate','shipment.start','shipment.complete','shipment.verify') THEN
  SELECT p.user_id,h.version,'shipment.'||h.action INTO recipient,current_rev,expected_event FROM public.shipment_execution_history h JOIN public.shipments s ON s.id=h.shipment_id JOIN public.listing_versions v ON v.id=s.listing_version_id JOIN public.listings l ON l.id=v.listing_id JOIN public.parties p ON p.id=l.manager_party_id WHERE h.id=e.aggregate_id;
  IF current_rev IS DISTINCT FROM rev OR expected_event IS DISTINCT FROM e.event_type THEN RETURN false; END IF;
 ELSIF e.aggregate_type='shipment_expense' AND e.event_type IN ('expense.proposed','expense.approved','expense.rejected','expense.closed') THEN
  SELECT p.user_id,x.version INTO recipient,current_rev FROM public.shipment_expenses x JOIN public.shipments s ON s.id=x.shipment_id JOIN public.listing_versions v ON v.id=s.listing_version_id JOIN public.listings l ON l.id=v.listing_id JOIN public.parties p ON p.id=l.manager_party_id WHERE x.id=e.aggregate_id;
 ELSIF e.aggregate_type='withdrawal' AND e.event_type IN ('withdrawal.pending','withdrawal.review','withdrawal.approved','withdrawal.rejected') THEN
  SELECT p.user_id,w.version INTO recipient,current_rev FROM public.withdrawals w JOIN public.parties p ON p.id=w.party_id WHERE w.id=e.aggregate_id;
 ELSIF e.aggregate_type='contribution_refund' AND e.event_type='contribution.refunded' THEN
  SELECT p.user_id,1 INTO recipient,current_rev FROM public.contribution_refunds r JOIN public.contributions c ON c.id=r.contribution_id JOIN public.parties p ON p.id=c.party_id WHERE r.id=e.aggregate_id AND c.source IN ('investor','manager');
 ELSIF e.aggregate_type='shipment_change_event' AND e.event_type IN ('shipment.amendment_applied','shipment.delay_reported','shipment.delay_resolved') THEN
  SELECT p.user_id,h.version,
   CASE WHEN h.amendment_id IS NOT NULL AND a.status='applied' AND a.version=h.version THEN 'shipment.amendment_applied'
        WHEN i.incident_kind='delay' AND h.action='report' THEN 'shipment.delay_reported'
        WHEN i.incident_kind='delay' AND h.action='resolve' THEN 'shipment.delay_resolved' END
  INTO recipient,current_rev,expected_event
  FROM public.shipment_change_events h
  LEFT JOIN public.shipment_amendment_requests a ON a.change_id=h.amendment_id
  LEFT JOIN public.shipment_plan_changes c ON c.id=a.change_id
  LEFT JOIN public.shipment_incident_reports i ON i.id=h.incident_id
  JOIN public.shipments s ON s.id=coalesce(c.shipment_id,i.shipment_id)
  JOIN public.listings l ON l.approved_version_id=s.listing_version_id
  JOIN public.parties p ON p.id=l.manager_party_id
  WHERE h.id=e.aggregate_id;
  IF current_rev IS DISTINCT FROM rev OR expected_event IS DISTINCT FROM e.event_type THEN RETURN false; END IF;
 ELSE RETURN false; END IF;
 IF recipient IS NULL OR current_rev IS NULL OR rev>current_rev OR NOT EXISTS(SELECT 1 FROM public.users WHERE id=recipient AND status='active' AND account_type='customer') THEN RETURN false; END IF;
 -- No monetary amount, bank destination, counterparty, evidence, reason or actor.
 body:=jsonb_build_object('entityId',e.aggregate_id,'eventId',e.id,'version',rev);
 k:='outbox-domain:'||e.id::text;
 INSERT INTO public.notifications(recipient_user_id,channel,template_code,payload,dedupe_key,status,delivered_at) VALUES(recipient,'in_app',e.event_type,body,k,'delivered',clock_timestamp()) ON CONFLICT(dedupe_key) DO NOTHING;
 SELECT * INTO n FROM public.notifications WHERE dedupe_key=k;
 IF NOT FOUND OR n.recipient_user_id<>recipient OR n.channel<>'in_app' OR n.template_code<>e.event_type OR n.status<>'delivered' OR n.payload IS DISTINCT FROM body THEN RAISE EXCEPTION 'notification identity conflict' USING ERRCODE='23514'; END IF;
 IF NOT public.outbox_finish(p_id,p_token,true,NULL) THEN RAISE EXCEPTION 'lease expired during dispatch' USING ERRCODE='40001'; END IF;
 RETURN true;
END $$;
REVOKE ALL ON FUNCTION public.outbox_claim_domain_notice(integer),public.outbox_dispatch_domain_notice(uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.outbox_claim_domain_notice(integer),public.outbox_dispatch_domain_notice(uuid,uuid) TO shehnat_outbox_worker;
COMMIT;
