BEGIN;
-- One statement snapshot across the authenticated customer's histories.
-- Requests and delivered notices are events, never evidence of payment.
CREATE FUNCTION public.investor_recent_activity(p_actor uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE owner_id uuid; result jsonb;
BEGIN
 SELECT p.id INTO owner_id FROM public.users u JOIN public.parties p ON p.user_id=u.id
 WHERE u.id=p_actor AND u.account_type='customer' AND u.status='active';
 IF NOT FOUND THEN RAISE EXCEPTION 'customer required' USING ERRCODE='42501'; END IF;

 WITH events AS (
   SELECT t.id, 'wallet'::text AS kind, t.posted_at AS occurred_at,
          sum(e.amount_cents)::text AS amount_cents
   FROM public.ledger_accounts la JOIN public.ledger_entries e ON e.account_id=la.id
   JOIN public.ledger_transactions t ON t.id=e.transaction_id
   WHERE la.party_id=owner_id AND la.kind='wallet' AND t.status='posted'
   GROUP BY t.id,t.posted_at
   UNION ALL
   SELECT r.id,'top_up_request',r.created_at,r.amount_cents::text
   FROM public.payment_requests r WHERE r.party_id=owner_id
   UNION ALL
   SELECT w.id,'withdrawal_request',w.created_at,w.amount_cents::text
   FROM public.withdrawals w WHERE w.party_id=owner_id
   UNION ALL
   SELECT n.id,'inbox',n.delivered_at,NULL::text
   FROM public.notifications n WHERE n.recipient_user_id=p_actor
     AND n.channel='in_app' AND n.status='delivered' AND n.delivered_at IS NOT NULL
 ), recent AS (
   SELECT * FROM events ORDER BY occurred_at DESC,id DESC,kind COLLATE "C" DESC LIMIT 20
 )
 SELECT jsonb_build_object('items',coalesce(jsonb_agg(to_jsonb(r)
   ORDER BY r.occurred_at DESC,r.id DESC,r.kind COLLATE "C" DESC),'[]'::jsonb))
 INTO result FROM recent r;
 RETURN result;
END $$;
REVOKE ALL ON FUNCTION public.investor_recent_activity(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.investor_recent_activity(uuid) TO shehnat_api_trade;
COMMIT;
