BEGIN;
CREATE FUNCTION public.overrun_staff_capabilities(p_actor uuid) RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT jsonb_build_object('operations',EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles r ON r.id=ur.role_id AND r.is_active WHERE u.id=p_actor AND u.account_type='staff' AND u.status='active' AND r.code IN ('operations','owner')),'finance',public.treasury_staff(p_actor) AND EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id AND r.is_active JOIN public.role_permissions rp ON rp.role_id=r.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=p_actor AND ur.revoked_at IS NULL AND pm.code='treasury.manage'))
$$;
CREATE FUNCTION public.overrun_staff_discovery(p_actor uuid,p_offset integer) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE caps jsonb; items jsonb;
BEGIN
 caps:=public.overrun_staff_capabilities(p_actor);
 IF NOT ((caps->>'operations')::boolean OR (caps->>'finance')::boolean) THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF p_offset IS NULL OR p_offset NOT BETWEEN 0 AND 100000 THEN RAISE EXCEPTION 'invalid offset' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.listing_id,q.shipment_id),'[]'::jsonb) INTO items FROM
 (SELECT l.id listing_id,v.name listing_name,l.listing_number,s.id shipment_id,s.name shipment_name FROM public.listings l JOIN public.listing_versions v ON v.id=l.approved_version_id JOIN public.shipments s ON s.listing_version_id=v.id WHERE l.status='live' ORDER BY l.id,s.id OFFSET p_offset LIMIT 101) q;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(items)>100 THEN items-100 ELSE items END,'hasMore',jsonb_array_length(items)>100);
END $$;
CREATE OR REPLACE FUNCTION public.overrun_quote(p_actor uuid,p_expense uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $quote$
DECLARE manager uuid; sh uuid;
BEGIN
 SELECT e.shipment_id,l.manager_party_id INTO sh,manager FROM public.shipment_expenses e JOIN public.shipments s ON s.id=e.shipment_id JOIN public.listing_versions v ON v.id=s.listing_version_id JOIN public.listings l ON l.id=v.listing_id WHERE e.id=p_expense;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF public.treasury_staff(p_actor) THEN PERFORM public.treasury_require_permission(p_actor); ELSE PERFORM public.shipment_actor(p_actor,manager); END IF;
 RETURN public.overrun_snapshot(p_expense)||jsonb_build_object('shipmentId',sh,'canPropose',(public.overrun_staff_capabilities(p_actor)->>'operations')::boolean,'executionEnabled',public.overrun_funding_enabled() AND public.treasury_funding_enabled() AND public.internal_funding_enabled());
END $quote$;

CREATE OR REPLACE FUNCTION public.overrun_read(p_actor uuid,p_listing uuid,p_offset integer) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $read$
DECLARE l public.listings%ROWTYPE; items jsonb; initial numeric; total numeric; excess numeric; target numeric; summary jsonb;
BEGIN
 SELECT * INTO l FROM public.listings WHERE id=p_listing AND approved_version_id IS NOT NULL FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF public.treasury_staff(p_actor) THEN PERFORM public.treasury_require_permission(p_actor); ELSE PERFORM public.shipment_actor(p_actor,l.manager_party_id); END IF;
 IF p_offset IS NULL OR p_offset NOT BETWEEN 0 AND 100000 THEN RAISE EXCEPTION 'invalid offset' USING ERRCODE='22023'; END IF;
 initial:=public.initial_funded_capital(l.id);
 SELECT funding_target_cents INTO target FROM public.listing_versions WHERE id=l.approved_version_id;
 SELECT raised_cents-refunded_cents INTO total FROM public.listing_capital_summary WHERE listing_id=l.id;
 SELECT coalesce(sum(c.amount_cents-coalesce(r.amount_cents,0)),0) INTO excess FROM public.contributions c JOIN public.funding_requests f ON f.id=c.funding_request_id AND f.request_type='overrun_fill' LEFT JOIN public.contribution_refunds r ON r.contribution_id=c.id WHERE c.listing_id=l.id;
 SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY x.created_at DESC,x.id DESC),'[]'::jsonb) INTO items FROM
 (SELECT o.id,o.expense_id,e.shipment_id,(p_actor NOT IN (o.requested_by,e.created_by) AND (public.overrun_staff_capabilities(p_actor)->>'finance')::boolean) can_decide,o.version,o.status,o.amount_cents::text,o.budget_excess_cents::text,o.proceeds_cents::text,o.shortfall_cents::text,o.reason,o.evidence_version_id,o.created_at,o.decision_reason,c.id contribution_id,c.ledger_transaction_id journal_id FROM public.expense_overrun_requests o JOIN public.shipment_expenses e ON e.id=o.expense_id LEFT JOIN public.funding_requests f ON f.overrun_request_id=o.id LEFT JOIN public.contributions c ON c.funding_request_id=f.id WHERE o.listing_id=p_listing ORDER BY o.created_at DESC,o.id DESC OFFSET p_offset LIMIT 101) x;
 summary:=public.proceeds_read(p_actor,p_listing,0);
 RETURN jsonb_build_object('listingId',p_listing,'originalTargetCents',target::text,'initialCapitalCents',initial::text,'overrunCapitalCents',excess::text,'totalNetCapitalCents',total::text,'reconciliationStatus',CASE WHEN total=initial+excess AND summary->>'reconciliationStatus'='matched' THEN 'matched' ELSE 'mismatch' END,'expectedEscrowCents',summary->>'expectedEscrowCents','actualEscrowCents',summary->>'actualEscrowCents','items',CASE WHEN jsonb_array_length(items)>100 THEN items-100 ELSE items END,'hasMore',jsonb_array_length(items)>100,'executionEnabled',public.overrun_funding_enabled() AND public.treasury_funding_enabled() AND public.internal_funding_enabled());
END $read$;

REVOKE ALL ON FUNCTION public.overrun_staff_capabilities(uuid),public.overrun_staff_discovery(uuid,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.overrun_staff_capabilities(uuid),public.overrun_staff_discovery(uuid,integer) TO shehnat_api_trade;
COMMIT;
