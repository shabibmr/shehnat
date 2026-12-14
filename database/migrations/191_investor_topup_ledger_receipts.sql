BEGIN;
-- B05-18: expose only verified, owned manual-credit and reversal journal references.
-- Preserve existing payment IDs, ordering, cursor, status overlay and read-only controls.
CREATE OR REPLACE FUNCTION public.investor_top_up_history_page(p_actor uuid,p_before uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE p_id uuid; anchor_time timestamptz; records jsonb;
BEGIN
 SELECT p.id INTO p_id FROM public.parties p JOIN public.users u ON u.id=p.user_id
 WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer';
 IF NOT FOUND THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF p_before IS NOT NULL THEN
  SELECT r.created_at INTO anchor_time FROM public.payment_requests r WHERE r.party_id=p_id AND r.id=p_before;
  IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.created_at DESC,q.id DESC),'[]'::jsonb)
 INTO records FROM (
  SELECT r.id,r.amount_cents::text,r.currency_code,
   CASE WHEN EXISTS(SELECT 1 FROM public.manual_topups t WHERE r.provider_code='manual_bank'
     AND r.merchant_reference='manual_bank:'||t.id AND t.reversed_at IS NOT NULL) THEN 'reversed' ELSE r.status END AS status,
   r.created_at,r.expires_at,credit.id AS credit_journal_id,reversal.id AS reversal_journal_id
  FROM public.payment_requests r
  LEFT JOIN public.manual_topups t ON r.provider_code='manual_bank'
    AND r.merchant_reference='manual_bank:'||t.id AND t.party_id=r.party_id
    AND t.amount_cents=r.amount_cents AND t.status='approved'
  LEFT JOIN public.payment_transactions pt ON pt.payment_request_id=r.id
    AND pt.status='credited' AND pt.provider_code='manual_bank'
    AND pt.amount_cents=r.amount_cents AND pt.currency_code=r.currency_code
    AND pt.ledger_transaction_id=t.ledger_transaction_id
  LEFT JOIN public.ledger_transactions credit ON credit.id=pt.ledger_transaction_id
    AND credit.status='posted' AND credit.kind='wallet_topup'
    AND (SELECT sum(e.amount_cents) FROM public.ledger_entries e
      JOIN public.ledger_accounts la ON la.id=e.account_id
      WHERE e.transaction_id=credit.id AND la.party_id=p_id
      AND la.kind='wallet' AND la.currency_code=r.currency_code)=r.amount_cents
  LEFT JOIN public.manual_topup_reversals rev ON rev.topup_id=t.id
    AND rev.status='approved' AND t.reversed_at IS NOT NULL
  LEFT JOIN public.ledger_transactions reversal ON reversal.id=rev.ledger_transaction_id
    AND reversal.status='posted' AND reversal.kind='wallet_topup_reversal'
    AND reversal.reverses_transaction_id=credit.id
    AND (SELECT sum(e.amount_cents) FROM public.ledger_entries e
      JOIN public.ledger_accounts la ON la.id=e.account_id
      WHERE e.transaction_id=reversal.id AND la.party_id=p_id
      AND la.kind='wallet' AND la.currency_code=r.currency_code)=-r.amount_cents
  WHERE r.party_id=p_id
   AND (p_before IS NULL OR (r.created_at,r.id)<(anchor_time,p_before))
  ORDER BY r.created_at DESC,r.id DESC LIMIT 51
 ) q;
 RETURN jsonb_build_object('currency','USD','initiationEnabled',false,'unavailableReason','payment_provider_not_configured',
  'items',CASE WHEN jsonb_array_length(records)>50 THEN records-50 ELSE records END,
  'hasMore',jsonb_array_length(records)>50,
  'nextCursor',CASE WHEN jsonb_array_length(records)>50 THEN records->49->>'id' ELSE NULL END);
END $$;
COMMIT;
