BEGIN;
-- Read-only recovery of the original actor's existing durable intent. No mutation,
-- retry, execution, broad journal access, or new financial policy.
CREATE FUNCTION public.staff_financial_command_outcome(p_actor uuid,p_family text,p_key text,p_kind text,p_target uuid,p_payload jsonb)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE caps jsonb; j record; state text;
BEGIN
 caps:=public.overrun_staff_capabilities(p_actor);
 IF NOT (coalesce((caps->>'operations')::boolean,false) OR coalesce((caps->>'finance')::boolean,false)) THEN
  RAISE EXCEPTION 'forbidden' USING ERRCODE='42501';
 END IF;
 IF p_family IS NULL OR p_family NOT IN ('sales','overrun') OR p_key IS NULL OR p_key !~ '^[A-Za-z0-9_.:-]{1,100}$'
 OR p_kind IS NULL OR p_target IS NULL OR jsonb_typeof(p_payload) IS DISTINCT FROM 'object'
 OR octet_length(p_payload::text)>16384 THEN RAISE EXCEPTION 'invalid command identity' USING ERRCODE='22023'; END IF;
 IF p_family='sales' THEN
  IF p_kind NOT IN ('invoice','invoice_confirm','invoice_return','invoice_resubmit','receipt','receipt_correct','receipt_decision','shortfall','shortfall_decision','reservation','reservation_decision') THEN
   RAISE EXCEPTION 'invalid command kind' USING ERRCODE='22023';
  END IF;
  SELECT x.id,x.kind,x.target_id,x.payload,x.version,x.outcome,x.completed_at INTO j FROM public.sales_command_journal x
  WHERE x.actor_id=p_actor AND x.command_key=p_key AND public.sales_command_access(x.actor_id,x.kind,x.target_id) IS TRUE;
  IF FOUND THEN p_payload:=public.sales_canonical_payload(p_payload); END IF;
 ELSE
  IF p_kind NOT IN ('proposal','decision') THEN RAISE EXCEPTION 'invalid command kind' USING ERRCODE='22023'; END IF;
  SELECT x.id,x.kind,x.target_id,x.payload,x.version,x.outcome,x.completed_at INTO j FROM public.overrun_command_journal x
  WHERE x.actor_id=p_actor AND x.command_key=p_key AND (
   (x.kind='proposal' AND (caps->>'operations')::boolean IS TRUE AND EXISTS(SELECT 1 FROM public.shipment_expenses e WHERE e.id=x.target_id))
   OR (x.kind='decision' AND (caps->>'finance')::boolean IS TRUE AND EXISTS(
    SELECT 1 FROM public.expense_overrun_requests o JOIN public.shipment_expenses e ON e.id=o.expense_id
    WHERE o.id=x.target_id AND x.actor_id<>o.requested_by AND x.actor_id<>e.created_by)));
 END IF;
 IF NOT FOUND THEN
  RETURN jsonb_build_object('state','unresolved','commandId',NULL,'outcome',NULL,'executionAuthorized',false);
 END IF;
 IF j.kind IS DISTINCT FROM p_kind OR j.target_id IS DISTINCT FROM p_target OR j.payload IS DISTINCT FROM p_payload THEN
  RAISE EXCEPTION 'command evidence conflict' USING ERRCODE='40001';
 END IF;
 IF j.version=1 AND j.outcome IS NULL AND j.completed_at IS NULL THEN state:='prepared';
 ELSIF j.version=2 AND j.completed_at IS NOT NULL AND jsonb_typeof(j.outcome)='object' AND jsonb_typeof(j.outcome->'status')='string' THEN
  state:=CASE WHEN j.outcome->>'status'='abandoned' THEN 'abandoned' ELSE 'recorded' END;
 ELSE RAISE EXCEPTION 'invalid command outcome evidence' USING ERRCODE='23514'; END IF;
 RETURN jsonb_build_object('state',state,'commandId',j.id,'outcome',j.outcome,'executionAuthorized',false);
END $$;
REVOKE ALL ON FUNCTION public.staff_financial_command_outcome(uuid,text,text,text,uuid,jsonb) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_financial_command_outcome(uuid,text,text,text,uuid,jsonb) TO shehnat_api_trade;
-- No direct journal/table grant. Existing execution functions and financial gates untouched.
COMMIT;
