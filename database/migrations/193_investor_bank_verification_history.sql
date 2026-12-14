BEGIN;
-- B04-11: expose bounded recent lifecycle evidence, not raw audit data.
CREATE OR REPLACE FUNCTION public.bank_account_list(p_actor uuid,p_after uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pt uuid; items jsonb; more boolean;
BEGIN
 SELECT p.id INTO pt FROM public.parties p JOIN public.users u ON u.id=p.user_id
 WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer';
 IF NOT FOUND THEN RAISE EXCEPTION 'customer required' USING ERRCODE='42501'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id),'[]'::jsonb) INTO items FROM
 (SELECT b.id,b.bank_name AS "bankName",b.bank_country_id AS "bankCountryId",b.account_holder_name AS "accountHolderName",
   b.swift_code AS "swiftCode",b.account_last_four AS "lastFour",b.verification_status AS status,b.version,
   b.decision_reason AS "decisionReason",b.submitted_at AS "submittedAt",
   CASE WHEN jsonb_array_length(hist.events)>20 THEN hist.events-20 ELSE hist.events END AS "verificationHistory",
   jsonb_array_length(hist.events)>20 AS "verificationHistoryHasMore"
  FROM public.party_bank_accounts b
  CROSS JOIN LATERAL (
   SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.version DESC,q."recordedAt" DESC,q.event),'[]'::jsonb) AS events
   FROM (
    SELECT e.action AS event,e.created_at AS "recordedAt",v.version
    FROM public.audit_logs e
    CROSS JOIN LATERAL (SELECT CASE WHEN jsonb_typeof(e.details->'version')='number'
     AND (e.details->>'version') ~ '^[1-9][0-9]{0,9} b.party_id=pt AND b.is_active AND (p_after IS NULL OR b.id>p_after)
  ORDER BY b.id LIMIT 51) q;
 more:=jsonb_array_length(items)>50;
 IF more THEN items:=items-50; END IF;
 RETURN jsonb_build_object('items',items,'nextCursor',CASE WHEN more THEN items->49->>'id' ELSE NULL END);
END $$;


     THEN (e.details->>'version')::bigint END AS version) v
    WHERE e.entity_type='party_bank_account' AND e.entity_id=b.id
     AND e.action IN ('bank_account.add','bank_account.resubmit','bank_account.verify','bank_account.reject','bank_account.remove')
     AND v.version BETWEEN 1 AND b.version
    ORDER BY v.version DESC,e.created_at DESC,e.id DESC LIMIT 21
   ) q
  ) hist WHERE b.party_id=pt AND b.is_active AND (p_after IS NULL OR b.id>p_after)
  ORDER BY b.id LIMIT 51) q;
 more:=jsonb_array_length(items)>50;
 IF more THEN items:=items-50; END IF;
 RETURN jsonb_build_object('items',items,'nextCursor',CASE WHEN more THEN items->49->>'id' ELSE NULL END);
END $$;

COMMIT;
