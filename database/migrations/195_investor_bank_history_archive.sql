BEGIN;
-- Owned lifecycle archive; current account label is not a historical snapshot.
CREATE FUNCTION public.investor_bank_history(p_actor uuid,p_before uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pt uuid; boundary timestamptz; items jsonb; more boolean;
BEGIN
 SELECT p.id INTO pt FROM public.parties p JOIN public.users u ON u.id=p.user_id
 WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer';
 IF NOT FOUND THEN RAISE EXCEPTION 'customer required' USING ERRCODE='42501'; END IF;
 IF p_before IS NOT NULL THEN
  SELECT e.created_at INTO boundary FROM public.audit_logs e JOIN public.party_bank_accounts b ON b.id=e.entity_id
  WHERE e.id=p_before AND b.party_id=pt AND e.entity_type='party_bank_account'
   AND e.action IN ('bank_account.add','bank_account.resubmit','bank_account.verify','bank_account.reject','bank_account.remove')
   AND CASE WHEN jsonb_typeof(e.details->'version')='number' AND (e.details->>'version') ~ '^[1-9][0-9]{0,9}$'
    THEN (e.details->>'version')::bigint BETWEEN 1 AND b.version ELSE false END;
  IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q."recordedAt" DESC,q.id DESC),'[]'::jsonb) INTO items
 FROM (
  SELECT e.id,b.id AS "accountId",b.bank_name AS "currentBankName",b.account_last_four AS "currentLastFour",
   b.is_active AS "currentlyActive",e.action AS event,e.created_at AS "recordedAt",v.version
  FROM public.party_bank_accounts b JOIN public.audit_logs e ON e.entity_id=b.id AND e.entity_type='party_bank_account'
  CROSS JOIN LATERAL (SELECT CASE WHEN jsonb_typeof(e.details->'version')='number'
    AND (e.details->>'version') ~ '^[1-9][0-9]{0,9}$' THEN (e.details->>'version')::bigint END AS version) v
  WHERE b.party_id=pt AND e.action IN ('bank_account.add','bank_account.resubmit','bank_account.verify','bank_account.reject','bank_account.remove')
   AND v.version BETWEEN 1 AND b.version
   AND (p_before IS NULL OR (e.created_at,e.id)<(boundary,p_before))
  ORDER BY e.created_at DESC,e.id DESC LIMIT 51
 ) q;
 more:=jsonb_array_length(items)>50;
 IF more THEN items:=items-50; END IF;
 RETURN jsonb_build_object('items',items,'nextCursor',CASE WHEN more THEN items->49->>'id' ELSE NULL END);
END $$;
REVOKE ALL ON FUNCTION public.investor_bank_history(uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.investor_bank_history(uuid,uuid) TO shehnat_api_trade;
COMMIT;
