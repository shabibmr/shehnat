BEGIN;
SET LOCAL search_path=public,pg_catalog;

-- An opportunity becomes a shipment by itself the moment it is fully funded, whichever
-- path brings the last dollar: Deal Broker, investor, staff-added investment, Treasury.
-- The manual operations command stays for deals funded while shipment execution was off.

-- No person opens these, so no person is recorded.
ALTER TABLE public.shipment_execution_runs ALTER COLUMN activated_by DROP NOT NULL;
ALTER TABLE public.shipment_execution_history ALTER COLUMN actor_id DROP NOT NULL;

CREATE FUNCTION public.shipment_open_when_funded(p_listing uuid) RETURNS void
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE l public.listings%ROWTYPE; sh uuid; escrow numeric; expected numeric;
BEGIN
 IF NOT public.shipment_execution_enabled() THEN RETURN; END IF;
 SELECT * INTO STRICT l FROM public.listings WHERE id=p_listing FOR UPDATE;
 IF l.status<>'live' OR EXISTS(SELECT 1 FROM public.listing_cancellations WHERE listing_id=l.id AND status IN ('proposed','approved','executed'))
  OR public.initial_funded_capital(l.id) IS DISTINCT FROM (SELECT funding_target_cents::numeric FROM public.listing_versions WHERE id=l.approved_version_id) THEN RETURN; END IF;
 -- Same cash check as the manual command. Before a shipment opens nothing has been sold or spent.
 SELECT b.balance_cents INTO escrow FROM public.ledger_accounts a JOIN public.ledger_balances b ON b.account_id=a.id WHERE a.listing_id=l.id AND a.kind='escrow';
 SELECT raised_cents-refunded_cents INTO expected FROM public.listing_capital_summary WHERE listing_id=l.id;
 FOR sh IN SELECT s.id FROM public.shipments s WHERE s.listing_version_id=l.approved_version_id AND NOT EXISTS(SELECT 1 FROM public.shipment_execution_runs r WHERE r.shipment_id=s.id) ORDER BY s.shipment_number LOOP
  IF escrow IS DISTINCT FROM expected THEN RAISE EXCEPTION 'escrow mismatch'; END IF;
  INSERT INTO public.shipment_execution_runs(shipment_id,activated_by) VALUES(sh,NULL);
  INSERT INTO public.shipment_stage_history(shipment_id,stage_id) SELECT sh,id FROM public.shipment_stages WHERE stage_no=0 ON CONFLICT DO NOTHING;
  INSERT INTO public.shipment_execution_history(shipment_id,step_id,actor_id,action,version) VALUES(sh,NULL,NULL,'activate',1);
  INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(NULL,'system','shipment.activate','shipment',sh,jsonb_build_object('reason','fully_funded','listingId',l.id));
 END LOOP;
END $$;
REVOKE ALL ON FUNCTION public.shipment_open_when_funded(uuid) FROM PUBLIC;

-- The Deal Broker and waiver paths record the contribution first and go live after it,
-- so both moments are watched; whichever comes second opens the shipment.
CREATE FUNCTION public.shipment_open_trigger() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 PERFORM public.shipment_open_when_funded((to_jsonb(NEW)->>TG_ARGV[0])::uuid);
 RETURN NULL;
END $$;
REVOKE ALL ON FUNCTION public.shipment_open_trigger() FROM PUBLIC;
CREATE TRIGGER open_shipment_when_funded AFTER INSERT ON public.contributions FOR EACH ROW EXECUTE FUNCTION public.shipment_open_trigger('listing_id');
CREATE TRIGGER open_shipment_when_live AFTER UPDATE OF status ON public.listings FOR EACH ROW WHEN (NEW.status='live' AND OLD.status IS DISTINCT FROM NEW.status) EXECUTE FUNCTION public.shipment_open_trigger('id');
COMMIT;
