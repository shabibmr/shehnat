BEGIN;
-- A zero payout settles without a journal (migration 209), so migration 143 hid it from the
-- investor's own returns. Accept it only with its matching zero-distribution execution receipt.
-- Same signature and result shape; CREATE OR REPLACE keeps the existing grants.
CREATE OR REPLACE FUNCTION public.investor_posted_returns_page(p_actor uuid,p_offset integer,p_limit integer)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE p_id uuid; items jsonb; fingerprint text;
BEGIN
 IF p_offset IS NULL OR p_offset NOT BETWEEN 0 AND 100000 OR p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'invalid pagination' USING ERRCODE='22023'; END IF;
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
 ), page AS (
  SELECT o.allocation_id,o.listing_id,o.listing_version_id,o.contribution_id,o.capital_cents,o.profit_loss_cents,o.payout_cents,o.posted_at
  FROM own o ORDER BY o.posted_at DESC,o.allocation_id DESC OFFSET p_offset LIMIT p_limit+1
 )
 SELECT coalesce((SELECT jsonb_agg(to_jsonb(q) ORDER BY q.posted_at DESC,q.allocation_id DESC) FROM page q),'[]'::jsonb),
  (SELECT encode(sha256(convert_to(coalesce(string_agg(encode(sha256(convert_to(to_jsonb(o)::text,'UTF8')),'hex'),'' ORDER BY o.posted_at DESC,o.allocation_id DESC),''),'UTF8')),'hex') FROM own o)
 INTO items,fingerprint;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(items)>p_limit THEN items-p_limit ELSE items END,'hasMore',jsonb_array_length(items)>p_limit,'snapshot',fingerprint);
END $$;
COMMIT;
