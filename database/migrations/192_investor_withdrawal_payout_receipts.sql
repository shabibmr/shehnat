BEGIN;
-- B08-14: customer-only payout confirmation metadata, not external bank proof.
-- No write, grant to a table, execution authorization or staff record disclosure.
CREATE FUNCTION public.investor_withdrawal_history(p_actor uuid,p_offset integer)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pt uuid; items jsonb;
BEGIN
 IF p_offset IS NULL OR p_offset NOT BETWEEN 0 AND 100000
 THEN RAISE EXCEPTION 'invalid pagination' USING ERRCODE='22023'; END IF;
 SELECT p.id INTO pt FROM public.parties p JOIN public.users u ON u.id=p.user_id
 WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer';
 IF NOT FOUND THEN RAISE EXCEPTION 'customer required' USING ERRCODE='42501'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.created_at DESC,q.id DESC),'[]'::jsonb) INTO items
 FROM (
  SELECT w.id,w.amount_cents::text,w.status,w.version,w.bank_name_snapshot,w.bank_last_four_snapshot,w.created_at,
   h.status AS hold_status,
   j.id AS payout_journal_id,
   CASE WHEN j.id IS NOT NULL THEN p.sent_on END AS payout_sent_on,
   CASE WHEN j.id IS NOT NULL THEN p.confirmed_at END AS payout_confirmed_at
  FROM public.withdrawals w
  JOIN public.fund_holds h ON h.id=w.fund_hold_id AND h.party_id=w.party_id
  LEFT JOIN public.withdrawal_payouts p ON p.withdrawal_id=w.id AND w.status='paid'
   AND h.status='consumed' AND h.amount_cents=w.amount_cents AND h.hold_type='withdrawal'
   AND p.failed_by IS NULL AND p.sent_by IS NOT NULL AND p.confirmed_by<>p.sent_by
   AND p.confirmed_at IS NOT NULL AND p.sent_on IS NOT NULL AND p.proof_document_version_id IS NOT NULL
  LEFT JOIN public.ledger_transactions j ON j.id=h.resolution_transaction_id AND p.withdrawal_id IS NOT NULL
   AND j.status='posted' AND j.kind='withdrawal_payout' AND j.reference=w.id::text
   AND EXISTS(SELECT 1 FROM public.ledger_entries e JOIN public.ledger_accounts la ON la.id=e.account_id
    WHERE e.transaction_id=j.id AND e.account_id=h.hold_account_id AND la.party_id=pt
     AND la.kind='withdrawal_hold' AND la.currency_code=w.currency_code AND e.amount_cents=-w.amount_cents)
   AND EXISTS(SELECT 1 FROM public.ledger_entries e JOIN public.ledger_accounts la ON la.id=e.account_id
    WHERE e.transaction_id=j.id AND la.kind='external' AND la.currency_code=w.currency_code AND e.amount_cents=w.amount_cents)
   AND (SELECT count(*) FROM public.ledger_entries e WHERE e.transaction_id=j.id)=2
  WHERE w.party_id=pt
  ORDER BY w.created_at DESC,w.id DESC OFFSET p_offset LIMIT 101
 ) q;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(items)>100 THEN items-100 ELSE items END,
 'hasMore',jsonb_array_length(items)>100,'externalPayoutEnabled',false);
END $$;
REVOKE ALL ON FUNCTION public.investor_withdrawal_history(uuid,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.investor_withdrawal_history(uuid,integer) TO shehnat_api_trade;
COMMIT;
