BEGIN;
-- IBD-12: account-wide realized returns summary over the same actor-scoped posted
-- allocations that investor_posted_returns_page lists (migration 211). The own set,
-- its order and its fingerprint are identical, so a client can check that the totals
-- and a fully paged list describe the same snapshot. Original posted allocations
-- only: corrections and late recoveries stay separate, as in the paged list.
-- Totals are exact decimal strings; nothing here posts, settles or changes money.
CREATE FUNCTION public.investor_posted_returns_summary(p_actor uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE p_id uuid; result jsonb;
BEGIN
 SELECT p.id INTO p_id FROM public.parties p JOIN public.users u ON u.id=p.user_id
 WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer';
 IF NOT FOUND THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 WITH own AS MATERIALIZED (
  SELECT a.id allocation_id,c.listing_id,c.listing_version_id,c.id contribution_id,a.capital_cents::text,a.profit_loss_cents::text,a.payout_cents::text,s.posted_at
  FROM public.settlements s JOIN public.settlement_allocations a ON a.settlement_version_id=s.approved_version_id
  JOIN public.contributions c ON c.id=a.contribution_id
  WHERE s.status='posted' AND c.party_id=p_id AND c.source='investor'
   AND (s.ledger_transaction_id IS NOT NULL OR EXISTS(SELECT 1 FROM public.settlement_v11_execution_receipts r
    WHERE r.settlement_id=s.id AND r.settlement_version_id=s.approved_version_id AND r.zero_distribution))
 )
 SELECT jsonb_build_object(
  'allocationCount',count(*)::text,
  'capitalCents',coalesce(sum(o.capital_cents::numeric),0)::text,
  'profitLossCents',coalesce(sum(o.profit_loss_cents::numeric),0)::text,
  'payoutCents',coalesce(sum(o.payout_cents::numeric),0)::text,
  'snapshot',encode(sha256(convert_to(coalesce(string_agg(encode(sha256(convert_to(to_jsonb(o)::text,'UTF8')),'hex'),'' ORDER BY o.posted_at DESC,o.allocation_id DESC),''),'UTF8')),'hex'))
 INTO result FROM own o;
 RETURN result;
END $$;
REVOKE ALL ON FUNCTION public.investor_posted_returns_summary(uuid) FROM PUBLIC;
DO $$ DECLARE r record; BEGIN
 FOR r IN SELECT DISTINCT grantee FROM information_schema.routine_privileges
  WHERE specific_schema='public' AND routine_name='investor_posted_returns_summary' AND grantee NOT IN (current_user,'PUBLIC') LOOP
  EXECUTE format('REVOKE ALL ON FUNCTION public.investor_posted_returns_summary(uuid) FROM %I',r.grantee);
 END LOOP;
END $$;
GRANT EXECUTE ON FUNCTION public.investor_posted_returns_summary(uuid) TO shehnat_api_trade;
COMMIT;
