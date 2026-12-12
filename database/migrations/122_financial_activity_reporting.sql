BEGIN;
-- Posted journal aggregate by kind; no account or participant identities.
CREATE FUNCTION public.staff_financial_activity(p_actor uuid,p_from date,p_until date) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_from IS NULL OR p_until IS NULL OR NOT isfinite(p_from) OR NOT isfinite(p_until) OR p_until<=p_from OR p_until-p_from>366 THEN RAISE EXCEPTION 'invalid report window' USING ERRCODE='22023'; END IF;
 RETURN jsonb_build_object('items',coalesce((SELECT jsonb_agg(jsonb_build_object('kind',kind,'journalCount',n::text,'grossDebitCents',debits::text,'grossCreditCents',credits::text,'netCents',(credits-debits)::text) ORDER BY kind)
 FROM (SELECT t.kind,count(DISTINCT t.id) n,coalesce(sum(-e.amount_cents::numeric) FILTER(WHERE e.amount_cents<0),0) debits,coalesce(sum(e.amount_cents::numeric) FILTER(WHERE e.amount_cents>0),0) credits
 FROM public.ledger_transactions t LEFT JOIN public.ledger_entries e ON e.transaction_id=t.id WHERE t.status='posted' AND t.posted_at>=p_from::timestamp AT TIME ZONE 'UTC' AND t.posted_at<p_until::timestamp AT TIME ZONE 'UTC' GROUP BY t.kind) q),'[]'::jsonb),
 'from',p_from::text,'until',p_until::text,'dateBasis','posted_at_utc','reconciliationStatus','not_certified','asOf',statement_timestamp());
END $$;
-- Current funding request status, filtered by creation date, not historical exposure.
CREATE FUNCTION public.staff_treasury_activity(p_actor uuid,p_from date,p_until date,p_status text,p_after uuid,p_limit integer) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE items jsonb; next_id uuid;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_from IS NULL OR p_until IS NULL OR NOT isfinite(p_from) OR NOT isfinite(p_until) OR p_until<=p_from OR p_until-p_from>366 OR p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 OR (p_status IS NOT NULL AND p_status NOT IN ('proposed','approved','rejected','executed','cancelled')) THEN RAISE EXCEPTION 'invalid report filters' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(jsonb_build_object('id',q.id,'listingId',q.listing_id,'requestType',q.request_type,'status',q.status,'amountCents',q.amount_cents::text,'createdAt',q.created_at) ORDER BY q.id),'[]'::jsonb) INTO items
 FROM (SELECT f.id,f.listing_id,f.request_type,f.status,f.amount_cents,f.created_at FROM public.funding_requests f WHERE f.created_at>=p_from::timestamp AT TIME ZONE 'UTC' AND f.created_at<p_until::timestamp AT TIME ZONE 'UTC' AND (p_status IS NULL OR f.status=p_status) AND (p_after IS NULL OR f.id>p_after) ORDER BY f.id LIMIT p_limit+1) q;
 IF jsonb_array_length(items)>p_limit THEN items:=items-p_limit;next_id:=(items->(p_limit-1)->>'id')::uuid; END IF;
 RETURN jsonb_build_object('items',items,'nextCursor',next_id,'dateBasis','created_at_utc','statusBasis','current','asOf',statement_timestamp());
END $$;
REVOKE ALL ON FUNCTION public.staff_financial_activity(uuid,date,date),public.staff_treasury_activity(uuid,date,date,text,uuid,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_financial_activity(uuid,date,date),public.staff_treasury_activity(uuid,date,date,text,uuid,integer) TO shehnat_api_trade;
COMMIT;
