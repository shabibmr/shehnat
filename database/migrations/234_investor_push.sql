BEGIN;
-- FCM push for Investor inbox notices (POL-15). Devices, per-group choices and
-- a delivery queue. Text sent is fixed wording; no payload leaves the database
-- except the listing id the notice is about.
CREATE TABLE public.push_devices(
 id uuid PRIMARY KEY DEFAULT uuidv7(),
 user_id uuid NOT NULL REFERENCES public.users(id),
 token text NOT NULL UNIQUE CHECK(length(token) BETWEEN 20 AND 4096),
 platform text NOT NULL CHECK(platform IN ('android','ios','web')),
 created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 revoked_at timestamptz
);
CREATE INDEX ix_push_devices_user ON public.push_devices(user_id) WHERE revoked_at IS NULL;
CREATE TABLE public.push_preferences(
 user_id uuid PRIMARY KEY REFERENCES public.users(id),
 identity boolean NOT NULL DEFAULT true,
 investments boolean NOT NULL DEFAULT true,
 shipments boolean NOT NULL DEFAULT true,
 money boolean NOT NULL DEFAULT true
);
CREATE TABLE public.push_deliveries(
 id uuid PRIMARY KEY DEFAULT uuidv7(),
 notification_id uuid NOT NULL REFERENCES public.notifications(id),
 device_id uuid NOT NULL REFERENCES public.push_devices(id),
 status text NOT NULL DEFAULT 'pending' CHECK(status IN ('pending','sending','sent','dead')),
 attempts integer NOT NULL DEFAULT 0,
 available_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 lease_token uuid,
 lease_until timestamptz,
 last_error_code text CHECK(last_error_code ~ '^[a-z_]{1,64}$'),
 UNIQUE(notification_id,device_id)
);
CREATE INDEX ix_push_deliveries_due ON public.push_deliveries(available_at) WHERE status IN ('pending','sending');
CREATE INDEX ix_notifications_push_recent ON public.notifications(delivered_at)
 WHERE channel='in_app' AND status='delivered';
ALTER TABLE public.push_devices ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.push_preferences ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.push_deliveries ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.push_devices,public.push_preferences,public.push_deliveries FROM PUBLIC;

CREATE FUNCTION public.push_group(p_template text) RETURNS text
LANGUAGE sql IMMUTABLE SET search_path=pg_catalog,pg_temp AS $$
 SELECT CASE split_part(p_template,'.',1)
  WHEN 'withdrawal' THEN 'money' WHEN 'wallet' THEN 'money' WHEN 'contribution' THEN 'money'
  WHEN 'shipment' THEN 'shipments'
  WHEN 'listing' THEN 'investments' WHEN 'expense' THEN 'investments'
  WHEN 'overrun' THEN 'investments' WHEN 'proceeds' THEN 'investments'
  ELSE 'identity' END
$$;

-- The listing a notice is about, or NULL. Never any other payload field.
CREATE FUNCTION public.notification_record_id(p_template text,p_payload jsonb) RETURNS uuid
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE family text:=split_part(p_template,'.',1); uuid_re constant text:='^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$';
 entity uuid; result uuid;
BEGIN
 IF family NOT IN ('listing','shipment','expense','overrun','proceeds') THEN RETURN NULL; END IF;
 IF coalesce(p_payload->>'listingId','') ~ uuid_re THEN
  SELECT id INTO result FROM public.listings WHERE id=(p_payload->>'listingId')::uuid;
  RETURN result;
 END IF;
 IF coalesce(p_payload->>'entityId','') !~ uuid_re THEN RETURN NULL; END IF;
 entity:=(p_payload->>'entityId')::uuid;
 IF family='listing' THEN
  SELECT id INTO result FROM public.listings WHERE id=entity;
 ELSIF family='expense' THEN
  SELECT v.listing_id INTO result FROM public.shipment_expenses x JOIN public.shipments s ON s.id=x.shipment_id
  JOIN public.listing_versions v ON v.id=s.listing_version_id WHERE x.id=entity;
 ELSIF family='shipment' THEN
  SELECT v.listing_id INTO result FROM public.shipment_execution_history h JOIN public.shipments s ON s.id=h.shipment_id
  JOIN public.listing_versions v ON v.id=s.listing_version_id WHERE h.id=entity;
  IF result IS NULL THEN
   SELECT v.listing_id INTO result FROM public.shipment_change_events h
   LEFT JOIN public.shipment_amendment_requests a ON a.change_id=h.amendment_id
   LEFT JOIN public.shipment_plan_changes c ON c.id=a.change_id
   LEFT JOIN public.shipment_incident_reports i ON i.id=h.incident_id
   JOIN public.shipments s ON s.id=coalesce(c.shipment_id,i.shipment_id)
   JOIN public.listing_versions v ON v.id=s.listing_version_id WHERE h.id=entity;
  END IF;
 END IF;
 RETURN result;
END $$;

CREATE FUNCTION public.push_require_customer(p_actor uuid) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.parties p ON p.user_id=u.id
  WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer') THEN
  RAISE EXCEPTION 'customer required' USING ERRCODE='42501'; END IF;
END $$;

-- Append-only consent evidence, one row per change.
CREATE FUNCTION public.push_record_consent(p_actor uuid,p_token text,p_granted boolean) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE hash text:=encode(sha256(convert_to(p_token,'UTF8')),'hex'); latest boolean; rev integer;
BEGIN
 PERFORM pg_advisory_xact_lock(hashtextextended('push-consent:'||p_actor::text,0));
 SELECT consent_granted INTO latest FROM public.external_notification_consent_events
  WHERE user_id=p_actor AND channel='push' AND destination_ref_hash=hash ORDER BY revision DESC LIMIT 1;
 IF latest IS NOT DISTINCT FROM p_granted THEN RETURN; END IF;
 SELECT coalesce(max(revision),0)+1 INTO rev FROM public.external_notification_consent_events
  WHERE user_id=p_actor AND channel='push';
 INSERT INTO public.external_notification_consent_events(user_id,channel,destination_ref_hash,revision,consent_granted,evidence_ref)
 VALUES(p_actor,'push',hash,rev,p_granted,CASE WHEN p_granted THEN 'investor-app:device-permission' ELSE 'investor-app:sign-out' END);
END $$;

CREATE FUNCTION public.investor_push_register(p_actor uuid,p_token text,p_platform text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 PERFORM public.push_require_customer(p_actor);
 -- A token moves with the device to whoever signs in; older queued notices do not.
 DELETE FROM public.push_deliveries d USING public.push_devices x
  WHERE d.device_id=x.id AND x.token=p_token AND x.user_id<>p_actor AND d.status IN ('pending','sending');
 INSERT INTO public.push_devices AS x(user_id,token,platform) VALUES(p_actor,p_token,p_platform)
 ON CONFLICT(token) DO UPDATE SET user_id=excluded.user_id,platform=excluded.platform,revoked_at=NULL,
  created_at=CASE WHEN x.user_id=excluded.user_id AND x.revoked_at IS NULL THEN x.created_at ELSE clock_timestamp() END;
 UPDATE public.push_devices SET revoked_at=clock_timestamp() WHERE id IN
  (SELECT id FROM public.push_devices WHERE user_id=p_actor AND revoked_at IS NULL ORDER BY created_at DESC,id DESC OFFSET 10);
 PERFORM public.push_record_consent(p_actor,p_token,true);
 RETURN jsonb_build_object('registered',true);
END $$;

CREATE FUNCTION public.investor_push_remove(p_actor uuid,p_token text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 PERFORM public.push_require_customer(p_actor);
 UPDATE public.push_devices SET revoked_at=clock_timestamp() WHERE token=p_token AND user_id=p_actor AND revoked_at IS NULL;
 IF FOUND THEN PERFORM public.push_record_consent(p_actor,p_token,false); END IF;
 RETURN jsonb_build_object('removed',true);
END $$;

CREATE FUNCTION public.investor_push_preferences(p_actor uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb;
BEGIN
 PERFORM public.push_require_customer(p_actor);
 SELECT to_jsonb(p)-'user_id' INTO result FROM public.push_preferences p WHERE user_id=p_actor;
 RETURN coalesce(result,jsonb_build_object('identity',true,'investments',true,'shipments',true,'money',true));
END $$;

CREATE FUNCTION public.investor_push_set_preferences(p_actor uuid,p_identity boolean,p_investments boolean,p_shipments boolean,p_money boolean) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 PERFORM public.push_require_customer(p_actor);
 INSERT INTO public.push_preferences VALUES(p_actor,p_identity,p_investments,p_shipments,p_money)
 ON CONFLICT(user_id) DO UPDATE SET identity=excluded.identity,investments=excluded.investments,
  shipments=excluded.shipments,money=excluded.money;
 RETURN public.investor_push_preferences(p_actor);
END $$;

-- Queues recent inbox notices, then leases due deliveries.
CREATE FUNCTION public.push_claim(p_limit integer,p_lease_seconds integer)
RETURNS TABLE(id uuid,lease_token uuid,token text,template_code text,notification_id uuid,record_id uuid)
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
#variable_conflict use_column
BEGIN
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 OR p_lease_seconds IS NULL OR p_lease_seconds NOT BETWEEN 10 AND 300 THEN
  RAISE EXCEPTION 'invalid claim' USING ERRCODE='22023'; END IF;
 INSERT INTO public.push_deliveries(notification_id,device_id)
 SELECT n.id,d.id FROM public.notifications n
 JOIN public.push_devices d ON d.user_id=n.recipient_user_id AND d.revoked_at IS NULL
 LEFT JOIN public.push_preferences p ON p.user_id=n.recipient_user_id
 WHERE n.channel='in_app' AND n.status='delivered' AND n.read_at IS NULL
  AND n.delivered_at>=d.created_at AND n.delivered_at>clock_timestamp()-interval '1 day'
  AND coalesce((to_jsonb(p)->>public.push_group(n.template_code))::boolean,true)
 ON CONFLICT(notification_id,device_id) DO NOTHING;
 UPDATE public.push_deliveries SET status='dead',lease_token=NULL,lease_until=NULL,last_error_code='attempts_exhausted'
  WHERE status='sending' AND lease_until<=clock_timestamp() AND attempts>=8;
 RETURN QUERY
 WITH candidate AS (
  SELECT q.id FROM public.push_deliveries q
  JOIN public.push_devices d ON d.id=q.device_id AND d.revoked_at IS NULL
  JOIN public.users u ON u.id=d.user_id AND u.status='active'
  WHERE (q.status='pending' AND q.available_at<=clock_timestamp()) OR (q.status='sending' AND q.lease_until<=clock_timestamp())
  ORDER BY q.available_at,q.id LIMIT p_limit FOR UPDATE OF q SKIP LOCKED
 ), leased AS (
  UPDATE public.push_deliveries q SET status='sending',attempts=q.attempts+1,lease_token=uuidv7(),
   lease_until=clock_timestamp()+make_interval(secs=>p_lease_seconds)
  FROM candidate c WHERE q.id=c.id RETURNING q.id,q.lease_token,q.device_id,q.notification_id
 )
 SELECT l.id,l.lease_token,d.token,n.template_code::text,n.id,public.notification_record_id(n.template_code,n.payload)
 FROM leased l JOIN public.push_devices d ON d.id=l.device_id JOIN public.notifications n ON n.id=l.notification_id;
END $$;

CREATE FUNCTION public.push_finish(p_id uuid,p_lease uuid,p_outcome text) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE q public.push_deliveries%ROWTYPE;
BEGIN
 IF p_outcome NOT IN ('sent','retry','invalid_token','rejected') THEN RAISE EXCEPTION 'invalid outcome' USING ERRCODE='22023'; END IF;
 SELECT * INTO q FROM public.push_deliveries WHERE id=p_id AND status='sending' AND lease_token=p_lease FOR UPDATE;
 IF NOT FOUND THEN RETURN false; END IF;
 UPDATE public.push_deliveries SET
  status=CASE WHEN p_outcome='sent' THEN 'sent' WHEN p_outcome='retry' AND q.attempts<8 THEN 'pending' ELSE 'dead' END,
  available_at=clock_timestamp()+make_interval(secs=>least(3600,30*(2^q.attempts)::integer)),
  lease_token=NULL,lease_until=NULL,last_error_code=CASE WHEN p_outcome='sent' THEN NULL ELSE p_outcome END
 WHERE id=p_id;
 IF p_outcome='invalid_token' THEN
  UPDATE public.push_devices SET revoked_at=clock_timestamp() WHERE id=q.device_id AND revoked_at IS NULL;
 END IF;
 RETURN true;
END $$;

-- The inbox now names the listing a notice is about, so a tap can open it.
CREATE OR REPLACE FUNCTION public.investor_inbox(p_actor uuid,p_before uuid,p_unread boolean)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE rows jsonb; unread_count bigint;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.parties p ON p.user_id=u.id
 WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer') THEN
 RAISE EXCEPTION 'customer required' USING ERRCODE='42501'; END IF;
 IF p_unread IS NULL THEN RAISE EXCEPTION 'invalid filter' USING ERRCODE='22023'; END IF;
 SELECT count(*) INTO unread_count FROM public.notifications
 WHERE recipient_user_id=p_actor AND channel='in_app' AND status='delivered' AND read_at IS NULL;
 SELECT coalesce(jsonb_agg(CASE WHEN q.record_id IS NULL THEN to_jsonb(q)-'record_id' ELSE to_jsonb(q) END ORDER BY q.id DESC),'[]'::jsonb) INTO rows
 FROM (SELECT n.id,n.created_at,n.delivered_at,n.read_at,
  public.notification_record_id(n.template_code,n.payload) AS record_id,
  CASE WHEN n.template_code IN (
   'kyc.submitted','kyc.approved','kyc.rejected','kyc.returned',
   'manager.submitted','manager.approved','manager.rejected','manager.returned','registration.reopened',
   'listing.approved','listing.review_closed','listing.funded','listing.withdrawn',
   'overrun.approve','overrun.reject','overrun.cancel','overrun.execute',
   'proceeds.approve','proceeds.reject','proceeds.cancel','proceeds.consumed',
   'shipment.activate','shipment.start','shipment.complete','shipment.verify',
   'shipment.amendment_applied','shipment.delay_reported','shipment.delay_resolved',
   'expense.proposed','expense.approved','expense.rejected','expense.closed',
   'withdrawal.pending','withdrawal.review','withdrawal.approved','withdrawal.rejected','withdrawal.paid','withdrawal.failed',
   'contribution.refunded','wallet.topup_credited','wallet.topup_reversed'
  ) THEN n.template_code ELSE 'account_notice' END AS notice
 FROM public.notifications n WHERE n.recipient_user_id=p_actor AND n.channel='in_app'
 AND n.status='delivered' AND (NOT p_unread OR n.read_at IS NULL)
 AND (p_before IS NULL OR n.id<p_before) ORDER BY n.id DESC LIMIT 51) q;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(rows)>50 THEN rows-50 ELSE rows END,
 'nextCursor',CASE WHEN jsonb_array_length(rows)>50 THEN rows->49->>'id' ELSE NULL END,
 'unreadCount',unread_count::text);
END $$;

DO $$ BEGIN
 IF NOT EXISTS(SELECT 1 FROM pg_roles WHERE rolname='shehnat_push_worker') THEN
  CREATE ROLE shehnat_push_worker NOLOGIN NOINHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;
 END IF;
END $$;
GRANT USAGE ON SCHEMA public TO shehnat_push_worker;
REVOKE ALL ON FUNCTION public.push_group(text),public.notification_record_id(text,jsonb),public.push_require_customer(uuid),
 public.push_record_consent(uuid,text,boolean),public.investor_push_register(uuid,text,text),public.investor_push_remove(uuid,text),
 public.investor_push_preferences(uuid),public.investor_push_set_preferences(uuid,boolean,boolean,boolean,boolean),
 public.push_claim(integer,integer),public.push_finish(uuid,uuid,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.investor_push_register(uuid,text,text),public.investor_push_remove(uuid,text),
 public.investor_push_preferences(uuid),public.investor_push_set_preferences(uuid,boolean,boolean,boolean,boolean) TO shehnat_api_trade;
GRANT EXECUTE ON FUNCTION public.push_claim(integer,integer),public.push_finish(uuid,uuid,text) TO shehnat_push_worker;
COMMIT;
