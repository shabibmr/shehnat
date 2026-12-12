BEGIN;
-- Read-only payment-request projection. No provider, initiation, posting or write grant.
CREATE FUNCTION public.investor_top_up_history(p_actor uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER
SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE p_id uuid; records jsonb;
BEGIN
 SELECT p.id INTO p_id FROM public.parties p JOIN public.users u ON u.id=p.user_id
 WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer';
 IF NOT FOUND THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.created_at DESC,q.id DESC),'[]'::jsonb)
 INTO records FROM (
   SELECT r.id,r.amount_cents::text,r.currency_code,r.status,r.created_at,r.expires_at
   FROM public.payment_requests r WHERE r.party_id=p_id
   ORDER BY r.created_at DESC,r.id DESC LIMIT 51
 ) q;
 RETURN jsonb_build_object('currency','USD','initiationEnabled',false,
   'unavailableReason','payment_provider_not_configured',
   'items',CASE WHEN jsonb_array_length(records)>50 THEN records-50 ELSE records END,
   'hasMore',jsonb_array_length(records)>50);
END $$;
REVOKE ALL ON FUNCTION public.investor_top_up_history(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.investor_top_up_history(uuid) TO shehnat_api_trade;
COMMIT;
