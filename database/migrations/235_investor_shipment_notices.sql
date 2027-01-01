BEGIN;
-- Shipment notices reach the Deal Broker; copy each to the investors with money in the deal.
CREATE FUNCTION public.copy_shipment_notice_to_investors() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 INSERT INTO public.notifications(recipient_user_id,channel,template_code,payload,dedupe_key,status,delivered_at)
 SELECT DISTINCT p.user_id,'in_app',NEW.template_code,NEW.payload,
  'investor-shipment:'||(NEW.payload->>'eventId')||':'||p.user_id::text,'delivered',NEW.delivered_at
 FROM public.contributions c
 JOIN public.parties p ON p.id=c.party_id
 JOIN public.users u ON u.id=p.user_id AND u.status='active' AND u.account_type='customer'
 WHERE c.listing_id=public.notification_record_id(NEW.template_code,NEW.payload)
  AND c.source='investor' AND p.user_id<>NEW.recipient_user_id
  AND NOT EXISTS(SELECT 1 FROM public.contribution_refunds r WHERE r.contribution_id=c.id)
 ON CONFLICT(dedupe_key) DO NOTHING;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.copy_shipment_notice_to_investors() FROM PUBLIC;
CREATE TRIGGER investor_shipment_notice AFTER INSERT ON public.notifications FOR EACH ROW
 WHEN (NEW.channel='in_app' AND NEW.template_code LIKE 'shipment.%' AND NEW.dedupe_key LIKE 'outbox-domain:%')
 EXECUTE FUNCTION public.copy_shipment_notice_to_investors();
COMMIT;
