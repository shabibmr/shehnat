BEGIN;
CREATE TABLE public.sales_command_journal (
 id uuid PRIMARY KEY DEFAULT uuidv7(),
 actor_id uuid NOT NULL REFERENCES public.users(id),
 command_key text NOT NULL CHECK(command_key ~ '^[A-Za-z0-9_.:-]{1,100}$'),
 kind text NOT NULL CHECK(kind IN ('invoice','invoice_confirm','invoice_return','invoice_resubmit','receipt','receipt_correct','receipt_decision','shortfall','shortfall_decision','reservation','reservation_decision')),
 target_id uuid NOT NULL,
 payload jsonb NOT NULL,
 created_at timestamptz NOT NULL DEFAULT now(),
 outcome jsonb,
 completed_at timestamptz,
 version integer NOT NULL DEFAULT 1 CHECK(version IN (1,2)),
 UNIQUE(actor_id,command_key),
 CHECK((outcome IS NULL)=(completed_at IS NULL) AND version=CASE WHEN outcome IS NULL THEN 1 ELSE 2 END)
);
CREATE UNIQUE INDEX sales_one_pending_intent ON public.sales_command_journal(actor_id,kind,target_id) WHERE outcome IS NULL;
ALTER TABLE public.sales_command_journal ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.sales_command_journal FROM PUBLIC;

CREATE TRIGGER immutable_sales_command BEFORE UPDATE OR DELETE ON public.sales_command_journal FOR EACH ROW EXECUTE FUNCTION public.overrun_command_guard();
CREATE FUNCTION public.sales_command_access(p_actor uuid,p_kind text,p_target uuid) RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE caps jsonb; maker uuid; sh uuid; manager uuid;
BEGIN
 caps:=public.overrun_staff_capabilities(p_actor);
 IF p_kind IN ('invoice','invoice_resubmit','receipt','receipt_correct','shortfall','reservation') THEN
 IF NOT (caps->>'operations')::boolean THEN RETURN false; END IF;
 ELSIF p_kind IN ('invoice_confirm','invoice_return','receipt_decision','shortfall_decision','reservation_decision') THEN
 IF NOT (caps->>'finance')::boolean THEN RETURN false; END IF;
 ELSE RETURN false; END IF;
 CASE
 WHEN p_kind='invoice' THEN sh:=p_target;
 WHEN p_kind IN ('invoice_confirm','invoice_return','invoice_resubmit','receipt','shortfall') THEN SELECT shipment_id,created_by INTO sh,maker FROM public.shipment_sales WHERE id=p_target;
 WHEN p_kind IN ('receipt_correct','receipt_decision') THEN SELECT s.shipment_id,r.created_by INTO sh,maker FROM public.shipment_receipt_requests r JOIN public.shipment_sales s ON s.id=r.sale_id WHERE r.id=p_target;
 WHEN p_kind='shortfall_decision' THEN SELECT s.shipment_id,r.requested_by INTO sh,maker FROM public.shipment_sale_shortfalls r JOIN public.shipment_sales s ON s.id=r.sale_id WHERE r.id=p_target;
 WHEN p_kind='reservation' THEN SELECT shipment_id INTO sh FROM public.shipment_expenses WHERE id=p_target;
 WHEN p_kind='reservation_decision' THEN SELECT e.shipment_id,r.requested_by INTO sh,maker FROM public.sale_proceeds_utilizations r JOIN public.shipment_expenses e ON e.id=r.target_expense_id WHERE r.id=p_target;
 END CASE;
 IF sh IS NULL OR (p_kind IN ('invoice_confirm','invoice_return','receipt_decision','shortfall_decision','reservation_decision') AND maker IS NOT DISTINCT FROM p_actor) THEN RETURN false; END IF;
 IF p_kind='receipt_correct' AND maker IS DISTINCT FROM p_actor THEN RETURN false; END IF;
 PERFORM public.sale_actor(p_actor,sh);
 RETURN true;
EXCEPTION WHEN insufficient_privilege OR no_data_found THEN RETURN false;
END $$;
-- Canonicalize only fields normalized by the underlying domain commands.
CREATE FUNCTION public.sales_canonical_payload(p jsonb) RETURNS jsonb LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp SET TimeZone='UTC' SET DateStyle='ISO, YMD' AS $$
DECLARE k text;
BEGIN
 FOREACH k IN ARRAY ARRAY['reason','invoiceReference','receivingAccountRef','payerName','externalReference'] LOOP
 IF jsonb_typeof(p->k)='string' THEN p:=jsonb_set(p,ARRAY[k],to_jsonb(CASE WHEN k='externalReference' THEN lower(btrim(p->>k)) ELSE btrim(p->>k) END)); END IF;
 END LOOP;
 FOREACH k IN ARRAY ARRAY['documentVersionId','receiptId'] LOOP
 IF jsonb_typeof(p->k)='string' THEN p:=jsonb_set(p,ARRAY[k],to_jsonb((p->>k)::uuid::text)); END IF;
 END LOOP;
 IF jsonb_typeof(p->'receivedAt')='string' THEN p:=jsonb_set(p,ARRAY['receivedAt'],to_jsonb((p->>'receivedAt')::timestamptz)); END IF;
 IF jsonb_typeof(p->'invoiceDate')='string' THEN p:=jsonb_set(p,ARRAY['invoiceDate'],to_jsonb((p->>'invoiceDate')::date)); END IF;
 RETURN p;
END $$;
REVOKE ALL ON FUNCTION public.sales_canonical_payload(jsonb) FROM PUBLIC;
CREATE FUNCTION public.sales_command_prepare(p_actor uuid,p_key text,p_kind text,p_target uuid,p jsonb) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE j public.sales_command_journal%ROWTYPE; keys text[]; k text;
BEGIN
 IF NOT public.sales_command_access(p_actor,p_kind,p_target) THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 keys:=CASE p_kind WHEN 'invoice' THEN ARRAY['invoiceReference','invoiceDate','amountCents','documentVersionId'] WHEN 'invoice_confirm' THEN ARRAY['version','reason'] WHEN 'invoice_return' THEN ARRAY['version','reason'] WHEN 'invoice_resubmit' THEN ARRAY['version','invoiceReference','invoiceDate','amountCents','documentVersionId'] WHEN 'receipt' THEN ARRAY['amountCents','receivedAt','receivingAccountRef','externalReference','payerName','documentVersionId'] WHEN 'receipt_correct' THEN ARRAY['version','documentVersionId'] WHEN 'receipt_decision' THEN ARRAY['version','action','reason'] WHEN 'shortfall' THEN ARRAY['version','reason','documentVersionId'] WHEN 'shortfall_decision' THEN ARRAY['expectedStatus','action','reason'] WHEN 'reservation' THEN ARRAY['receiptId','amountCents','reason','documentVersionId'] WHEN 'reservation_decision' THEN ARRAY['version','action','reason'] END;
 IF p_key IS NULL OR p_key !~ '^[A-Za-z0-9_.:-]{1,100}$' OR jsonb_typeof(p) IS DISTINCT FROM 'object' OR NOT(p ?& keys) OR (p-keys)<>'{}'::jsonb THEN RAISE EXCEPTION 'invalid command' USING ERRCODE='22023'; END IF;
 FOREACH k IN ARRAY keys LOOP
 IF k='version' THEN
 IF jsonb_typeof(p->k) IS DISTINCT FROM 'number' OR coalesce(p->>k,'') !~ '^[1-9][0-9]{0,8}$' THEN RAISE EXCEPTION 'invalid version' USING ERRCODE='22023'; END IF;
 ELSIF jsonb_typeof(p->k) IS DISTINCT FROM 'string' OR length(btrim(coalesce(p->>k,''))) NOT BETWEEN 1 AND (CASE WHEN k='reason' THEN 1000 ELSE 200 END) THEN RAISE EXCEPTION 'invalid field' USING ERRCODE='22023';
 END IF;
 END LOOP;
 IF p ? 'amountCents' AND (p->>'amountCents' !~ '^[1-9][0-9]{0,11}$' OR (p->>'amountCents')::numeric>100000000000) THEN RAISE EXCEPTION 'invalid amount' USING ERRCODE='22023'; END IF;
 IF p_kind='shortfall_decision' AND p->>'expectedStatus' NOT IN ('proposed','approved') THEN RAISE EXCEPTION 'invalid status' USING ERRCODE='22023'; END IF;
 p:=public.sales_canonical_payload(p);
 PERFORM pg_advisory_xact_lock(hashtextextended(p_actor::text||':'||p_key,0));
 INSERT INTO public.sales_command_journal(actor_id,command_key,kind,target_id,payload) VALUES(p_actor,p_key,p_kind,p_target,p) ON CONFLICT(actor_id,command_key) DO NOTHING;
 SELECT * INTO STRICT j FROM public.sales_command_journal WHERE actor_id=p_actor AND command_key=p_key;
 IF j.kind IS DISTINCT FROM p_kind OR j.target_id IS DISTINCT FROM p_target OR j.payload IS DISTINCT FROM p THEN RAISE EXCEPTION 'command conflict' USING ERRCODE='40001'; END IF;
 RETURN jsonb_build_object('id',j.id,'outcome',j.outcome);
END $$;
ALTER FUNCTION public.sale_propose(uuid,uuid,text,date,bigint,uuid) RENAME TO sale_propose_internal;
REVOKE ALL ON FUNCTION public.sale_propose_internal(uuid,uuid,text,date,bigint,uuid) FROM PUBLIC,shehnat_api_trade;
ALTER FUNCTION public.sale_confirm(uuid,uuid,integer,text) RENAME TO sale_confirm_internal;
REVOKE ALL ON FUNCTION public.sale_confirm_internal(uuid,uuid,integer,text) FROM PUBLIC,shehnat_api_trade;
ALTER FUNCTION public.sale_return(uuid,uuid,integer,text) RENAME TO sale_return_internal;
REVOKE ALL ON FUNCTION public.sale_return_internal(uuid,uuid,integer,text) FROM PUBLIC,shehnat_api_trade;
ALTER FUNCTION public.sale_resubmit(uuid,uuid,integer,text,date,bigint,uuid) RENAME TO sale_resubmit_internal;
REVOKE ALL ON FUNCTION public.sale_resubmit_internal(uuid,uuid,integer,text,date,bigint,uuid) FROM PUBLIC,shehnat_api_trade;
ALTER FUNCTION public.sale_receipt_submit(uuid,uuid,bigint,timestamptz,text,text,text,uuid,text) RENAME TO sale_receipt_submit_internal;
REVOKE ALL ON FUNCTION public.sale_receipt_submit_internal(uuid,uuid,bigint,timestamptz,text,text,text,uuid,text) FROM PUBLIC,shehnat_api_trade;
ALTER FUNCTION public.sale_receipt_correct(uuid,uuid,integer,uuid) RENAME TO sale_receipt_correct_internal;
REVOKE ALL ON FUNCTION public.sale_receipt_correct_internal(uuid,uuid,integer,uuid) FROM PUBLIC,shehnat_api_trade;
ALTER FUNCTION public.sale_receipt_decide(uuid,uuid,integer,text,text) RENAME TO sale_receipt_decide_internal;
REVOKE ALL ON FUNCTION public.sale_receipt_decide_internal(uuid,uuid,integer,text,text) FROM PUBLIC,shehnat_api_trade;
ALTER FUNCTION public.sale_shortfall_propose(uuid,uuid,integer,text,uuid) RENAME TO sale_shortfall_propose_internal;
REVOKE ALL ON FUNCTION public.sale_shortfall_propose_internal(uuid,uuid,integer,text,uuid) FROM PUBLIC,shehnat_api_trade;
ALTER FUNCTION public.sale_shortfall_decide(uuid,uuid,text,text) RENAME TO sale_shortfall_decide_internal;
REVOKE ALL ON FUNCTION public.sale_shortfall_decide_internal(uuid,uuid,text,text) FROM PUBLIC,shehnat_api_trade;
ALTER FUNCTION public.proceeds_propose(uuid,uuid,uuid,bigint,text,uuid,text) RENAME TO proceeds_propose_internal;
REVOKE ALL ON FUNCTION public.proceeds_propose_internal(uuid,uuid,uuid,bigint,text,uuid,text) FROM PUBLIC,shehnat_api_trade;
ALTER FUNCTION public.proceeds_decide(uuid,uuid,integer,text,text) RENAME TO proceeds_decide_internal;
REVOKE ALL ON FUNCTION public.proceeds_decide_internal(uuid,uuid,integer,text,text) FROM PUBLIC,shehnat_api_trade;
CREATE FUNCTION public.sales_command_run(p_actor uuid,p_id uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE j public.sales_command_journal%ROWTYPE; p jsonb; result jsonb; current_status text;
BEGIN
 SELECT * INTO j FROM public.sales_command_journal WHERE id=p_id AND actor_id=p_actor FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF NOT public.sales_command_access(p_actor,j.kind,j.target_id) THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF j.outcome->>'status'='abandoned' THEN RAISE EXCEPTION 'abandoned command' USING ERRCODE='40001'; END IF;
 IF j.outcome IS NOT NULL THEN RETURN j.outcome||jsonb_build_object('replayed',true); END IF;
 p:=j.payload;
 IF j.kind='shortfall_decision' THEN
 -- Match the existing listing-before-sale-before-shortfall lock order.
 PERFORM public.expense_context((SELECT s.shipment_id FROM public.shipment_sale_shortfalls q JOIN public.shipment_sales s ON s.id=q.sale_id WHERE q.id=j.target_id));
 PERFORM 1 FROM public.shipment_sales WHERE id=(SELECT sale_id FROM public.shipment_sale_shortfalls WHERE id=j.target_id) FOR UPDATE;
 SELECT status INTO current_status FROM public.shipment_sale_shortfalls WHERE id=j.target_id FOR UPDATE;
 IF current_status IS DISTINCT FROM p->>'expectedStatus' THEN RAISE EXCEPTION 'stale shortfall' USING ERRCODE='40001'; END IF;
 END IF;
 CASE j.kind WHEN 'invoice' THEN result:=public.sale_propose_internal(p_actor,j.target_id,p->>'invoiceReference',(p->>'invoiceDate')::date,(p->>'amountCents')::bigint,(p->>'documentVersionId')::uuid);
 WHEN 'invoice_confirm' THEN result:=public.sale_confirm_internal(p_actor,j.target_id,(p->>'version')::integer,p->>'reason');
 WHEN 'invoice_return' THEN result:=public.sale_return_internal(p_actor,j.target_id,(p->>'version')::integer,p->>'reason');
 WHEN 'invoice_resubmit' THEN result:=public.sale_resubmit_internal(p_actor,j.target_id,(p->>'version')::integer,p->>'invoiceReference',(p->>'invoiceDate')::date,(p->>'amountCents')::bigint,(p->>'documentVersionId')::uuid);
 WHEN 'receipt' THEN result:=public.sale_receipt_submit_internal(p_actor,j.target_id,(p->>'amountCents')::bigint,(p->>'receivedAt')::timestamptz,p->>'receivingAccountRef',p->>'externalReference',p->>'payerName',(p->>'documentVersionId')::uuid,j.command_key);
 WHEN 'receipt_correct' THEN result:=public.sale_receipt_correct_internal(p_actor,j.target_id,(p->>'version')::integer,(p->>'documentVersionId')::uuid);
 WHEN 'receipt_decision' THEN result:=public.sale_receipt_decide_internal(p_actor,j.target_id,(p->>'version')::integer,p->>'action',p->>'reason');
 WHEN 'shortfall' THEN result:=public.sale_shortfall_propose_internal(p_actor,j.target_id,(p->>'version')::integer,p->>'reason',(p->>'documentVersionId')::uuid);
 WHEN 'shortfall_decision' THEN result:=public.sale_shortfall_decide_internal(p_actor,j.target_id,p->>'action',p->>'reason');
 WHEN 'reservation' THEN result:=public.proceeds_propose_internal(p_actor,(p->>'receiptId')::uuid,j.target_id,(p->>'amountCents')::bigint,p->>'reason',(p->>'documentVersionId')::uuid,j.command_key);
 WHEN 'reservation_decision' THEN result:=public.proceeds_decide_internal(p_actor,j.target_id,(p->>'version')::integer,p->>'action',p->>'reason'); END CASE;
 UPDATE public.sales_command_journal SET outcome=result,completed_at=now(),version=version+1 WHERE id=j.id;
 RETURN result;
END $$;
CREATE FUNCTION public.sales_command_list(p_actor uuid,p_offset integer) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE caps jsonb; items jsonb;
BEGIN
 caps:=public.overrun_staff_capabilities(p_actor);
 IF NOT ((caps->>'operations')::boolean OR (caps->>'finance')::boolean) THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF p_offset IS NULL OR p_offset NOT BETWEEN 0 AND 100000 THEN RAISE EXCEPTION 'invalid offset' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.created_at DESC,q.id DESC),'[]'::jsonb) INTO items FROM (SELECT id,kind,target_id,payload,outcome,version,created_at,completed_at FROM public.sales_command_journal WHERE actor_id=p_actor AND public.sales_command_access(p_actor,kind,target_id) ORDER BY created_at DESC,id DESC OFFSET p_offset LIMIT 101) q;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(items)>100 THEN items-100 ELSE items END,'hasMore',jsonb_array_length(items)>100);
END $$;
CREATE FUNCTION public.sales_command_abandon(p_actor uuid,p_id uuid,p_version integer,p_reason text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE j public.sales_command_journal%ROWTYPE; result jsonb;
BEGIN
 IF p_version IS DISTINCT FROM 1 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid abandonment' USING ERRCODE='22023'; END IF;
 SELECT * INTO j FROM public.sales_command_journal WHERE id=p_id AND actor_id=p_actor FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF NOT public.sales_command_access(p_actor,j.kind,j.target_id) THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF j.outcome->>'status'='abandoned' AND j.outcome->>'reason'=btrim(p_reason) THEN RETURN j.outcome||jsonb_build_object('replayed',true); END IF;
 IF j.outcome IS NOT NULL OR j.version<>p_version THEN RAISE EXCEPTION 'already resolved' USING ERRCODE='40001'; END IF;
 result:=jsonb_build_object('id',j.id,'status','abandoned','reason',btrim(p_reason),'version',2,'replayed',false);
 UPDATE public.sales_command_journal SET outcome=result,completed_at=now(),version=2 WHERE id=j.id;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','sales.command_abandon','sales_command',j.id,result);
 RETURN result;
END $$;
REVOKE ALL ON FUNCTION public.sales_command_access(uuid,text,uuid),public.sales_command_prepare(uuid,text,text,uuid,jsonb),public.sales_command_run(uuid,uuid),public.sales_command_list(uuid,integer),public.sales_command_abandon(uuid,uuid,integer,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.sales_command_access(uuid,text,uuid),public.sales_command_prepare(uuid,text,text,uuid,jsonb),public.sales_command_run(uuid,uuid),public.sales_command_list(uuid,integer),public.sales_command_abandon(uuid,uuid,integer,text) TO shehnat_api_trade;
CREATE FUNCTION public.sales_staff_accounts(p_actor uuid,p_sale uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE items jsonb;
BEGIN
 IF NOT public.sales_command_access(p_actor,'receipt',p_sale) THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 SELECT coalesce(jsonb_agg(jsonb_build_object('accountRef',account_ref) ORDER BY account_ref),'[]'::jsonb) INTO items FROM public.sale_receiving_accounts WHERE is_active;
 RETURN jsonb_build_object('items',items);
END $$;
CREATE FUNCTION public.sales_reservation_context(p_actor uuid,p_target uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE sh uuid; doc uuid;
BEGIN
 SELECT e.shipment_id,u.evidence_version_id INTO sh,doc FROM public.sale_proceeds_utilizations u JOIN public.shipment_expenses e ON e.id=u.target_expense_id WHERE u.id=p_target;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF NOT ((public.overrun_staff_capabilities(p_actor)->>'operations')::boolean OR (public.overrun_staff_capabilities(p_actor)->>'finance')::boolean) THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 PERFORM public.sale_actor(p_actor,sh);
 RETURN jsonb_build_object('shipmentId',sh,'documentVersionId',doc);
END $$;
REVOKE ALL ON FUNCTION public.sales_staff_accounts(uuid,uuid),public.sales_reservation_context(uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.sales_staff_accounts(uuid,uuid),public.sales_reservation_context(uuid,uuid) TO shehnat_api_trade;
-- Reauthorize legacy commands without executing a mutation or consulting mutable lifecycle state,
-- except where the original cancellation authority depends on the absence of approval.
CREATE FUNCTION public.sales_legacy_authorize(p_actor uuid,p_kind text,p_target uuid,p jsonb) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE sh uuid; maker uuid; manager uuid; approved uuid;
BEGIN
 CASE
 WHEN p_kind='invoice' THEN sh:=p_target;
 WHEN p_kind IN ('invoice_confirm','invoice_return','invoice_resubmit','receipt','shortfall') THEN SELECT shipment_id,created_by INTO sh,maker FROM public.shipment_sales WHERE id=p_target;
 WHEN p_kind IN ('receipt_correct','receipt_decision') THEN SELECT s.shipment_id,r.created_by INTO sh,maker FROM public.shipment_receipt_requests r JOIN public.shipment_sales s ON s.id=r.sale_id WHERE r.id=p_target;
 WHEN p_kind='shortfall_decision' THEN SELECT s.shipment_id,r.requested_by INTO sh,maker FROM public.shipment_sale_shortfalls r JOIN public.shipment_sales s ON s.id=r.sale_id WHERE r.id=p_target;
 WHEN p_kind='reservation' THEN SELECT shipment_id INTO sh FROM public.shipment_expenses WHERE id=p_target;
 WHEN p_kind='reservation_decision' THEN SELECT e.shipment_id,r.requested_by,r.approved_by INTO sh,maker,approved FROM public.sale_proceeds_utilizations r JOIN public.shipment_expenses e ON e.id=r.target_expense_id WHERE r.id=p_target;
 ELSE RAISE EXCEPTION 'invalid command' USING ERRCODE='22023';
 END CASE;
 IF sh IS NULL THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 manager:=public.sale_actor(p_actor,sh);
 IF p_kind IN ('invoice_confirm','invoice_return','receipt_decision','shortfall_decision','reservation_decision') THEN
 IF p_kind='reservation_decision' AND p->>'action'='cancel' AND maker=p_actor AND approved IS NULL THEN
 PERFORM public.shipment_actor(p_actor,manager);
 ELSE
 PERFORM public.treasury_require_permission(p_actor);
 IF maker=p_actor THEN RAISE EXCEPTION 'independent reviewer required' USING ERRCODE='42501'; END IF;
 END IF;
 ELSIF p_kind IN ('invoice','invoice_resubmit','reservation') THEN
 PERFORM public.shipment_actor(p_actor,manager);
 IF p_kind='invoice_resubmit' AND maker IS DISTINCT FROM p_actor THEN RAISE EXCEPTION 'maker required' USING ERRCODE='42501'; END IF;
 ELSIF p_kind='receipt_correct' AND maker IS DISTINCT FROM p_actor THEN RAISE EXCEPTION 'maker required' USING ERRCODE='42501';
 ELSIF p_kind='shortfall' AND public.shipment_actor(p_actor,manager)<>'operations' THEN RAISE EXCEPTION 'operations required' USING ERRCODE='42501';
 END IF;
END $$;
REVOKE ALL ON FUNCTION public.sales_legacy_authorize(uuid,text,uuid,jsonb) FROM PUBLIC;
-- Legacy callers retain the original domain authorization, with a journal receipt
-- in the same transaction. Failed legacy commands roll back their intent.
CREATE FUNCTION public.sales_legacy_apply(p_actor uuid,p_kind text,p_target uuid,p jsonb,p_key text DEFAULT NULL) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE j public.sales_command_journal%ROWTYPE; result jsonb; k text; caps jsonb;
BEGIN
 -- Legacy calls are authorized by the original domain functions even for managers.
 -- Serialize retries before taking listing/expense locks.
 PERFORM public.sales_legacy_authorize(p_actor,p_kind,p_target,p);
 p:=public.sales_canonical_payload(p);
 k:=coalesce(p_key,'legacy:'||encode(sha256(convert_to(jsonb_build_array(p_kind,p_target,p)::text,'UTF8')),'hex'));
 IF k !~ '^[A-Za-z0-9_.:-]{1,100}$' THEN RAISE EXCEPTION 'invalid key' USING ERRCODE='22023'; END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended(p_actor::text||':'||k,0));
 SELECT * INTO j FROM public.sales_command_journal WHERE actor_id=p_actor AND command_key=k FOR UPDATE;
 IF FOUND THEN
 IF j.kind IS DISTINCT FROM p_kind OR j.target_id IS DISTINCT FROM p_target OR j.payload IS DISTINCT FROM p THEN RAISE EXCEPTION 'command conflict' USING ERRCODE='40001'; END IF;
 IF j.outcome->>'status'='abandoned' THEN RAISE EXCEPTION 'command abandoned' USING ERRCODE='40001'; END IF;
 -- Do not expose a historical result via legacy calls without reauthorization.
 IF j.outcome IS NOT NULL THEN
  RETURN j.outcome||jsonb_build_object('replayed',true);
 END IF;
 ELSE
 INSERT INTO public.sales_command_journal(actor_id,command_key,kind,target_id,payload) VALUES(p_actor,k,p_kind,p_target,p) RETURNING * INTO j;
 END IF;
 CASE p_kind
 WHEN 'invoice' THEN result:=public.sale_propose_internal(p_actor,j.target_id,p->>'invoiceReference',(p->>'invoiceDate')::date,(p->>'amountCents')::bigint,(p->>'documentVersionId')::uuid);
 WHEN 'invoice_confirm' THEN result:=public.sale_confirm_internal(p_actor,j.target_id,(p->>'version')::integer,p->>'reason');
 WHEN 'invoice_return' THEN result:=public.sale_return_internal(p_actor,j.target_id,(p->>'version')::integer,p->>'reason');
 WHEN 'invoice_resubmit' THEN result:=public.sale_resubmit_internal(p_actor,j.target_id,(p->>'version')::integer,p->>'invoiceReference',(p->>'invoiceDate')::date,(p->>'amountCents')::bigint,(p->>'documentVersionId')::uuid);
 WHEN 'receipt' THEN result:=public.sale_receipt_submit_internal(p_actor,j.target_id,(p->>'amountCents')::bigint,(p->>'receivedAt')::timestamptz,p->>'receivingAccountRef',p->>'externalReference',p->>'payerName',(p->>'documentVersionId')::uuid,k);
 WHEN 'receipt_correct' THEN result:=public.sale_receipt_correct_internal(p_actor,j.target_id,(p->>'version')::integer,(p->>'documentVersionId')::uuid);
 WHEN 'receipt_decision' THEN result:=public.sale_receipt_decide_internal(p_actor,j.target_id,(p->>'version')::integer,p->>'action',p->>'reason');
 WHEN 'shortfall' THEN result:=public.sale_shortfall_propose_internal(p_actor,j.target_id,(p->>'version')::integer,p->>'reason',(p->>'documentVersionId')::uuid);
 WHEN 'shortfall_decision' THEN result:=public.sale_shortfall_decide_internal(p_actor,j.target_id,p->>'action',p->>'reason');
 WHEN 'reservation' THEN result:=public.proceeds_propose_internal(p_actor,(p->>'receiptId')::uuid,j.target_id,(p->>'amountCents')::bigint,p->>'reason',(p->>'documentVersionId')::uuid,k);
 WHEN 'reservation_decision' THEN result:=public.proceeds_decide_internal(p_actor,j.target_id,(p->>'version')::integer,p->>'action',p->>'reason');
 ELSE RAISE EXCEPTION 'invalid command' USING ERRCODE='22023'; END CASE;
 IF j.outcome IS NULL THEN UPDATE public.sales_command_journal SET outcome=result,completed_at=now(),version=2 WHERE id=j.id; END IF;
 RETURN result;
END $$;
REVOKE ALL ON FUNCTION public.sales_legacy_apply(uuid,text,uuid,jsonb,text) FROM PUBLIC;
CREATE FUNCTION public.sale_propose(p_actor uuid,p_shipment uuid,p_invoice text,p_date date,p_amount bigint,p_doc uuid) RETURNS jsonb LANGUAGE sql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$ SELECT public.sales_legacy_apply(p_actor,'invoice',p_shipment,jsonb_build_object('invoiceReference',p_invoice,'invoiceDate',p_date::text,'amountCents',p_amount::text,'documentVersionId',p_doc)) $$;
REVOKE ALL ON FUNCTION public.sale_propose(uuid,uuid,text,date,bigint,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.sale_propose(uuid,uuid,text,date,bigint,uuid) TO shehnat_api_trade;
CREATE FUNCTION public.sale_confirm(p_actor uuid,p_sale uuid,p_version integer,p_reason text) RETURNS jsonb LANGUAGE sql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$ SELECT public.sales_legacy_apply(p_actor,'invoice_confirm',p_sale,jsonb_build_object('version',p_version,'reason',p_reason)) $$;
REVOKE ALL ON FUNCTION public.sale_confirm(uuid,uuid,integer,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.sale_confirm(uuid,uuid,integer,text) TO shehnat_api_trade;
CREATE FUNCTION public.sale_return(p_actor uuid,p_sale uuid,p_version integer,p_reason text) RETURNS jsonb LANGUAGE sql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$ SELECT public.sales_legacy_apply(p_actor,'invoice_return',p_sale,jsonb_build_object('version',p_version,'reason',p_reason)) $$;
REVOKE ALL ON FUNCTION public.sale_return(uuid,uuid,integer,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.sale_return(uuid,uuid,integer,text) TO shehnat_api_trade;
CREATE FUNCTION public.sale_resubmit(p_actor uuid,p_sale uuid,p_version integer,p_invoice text,p_date date,p_amount bigint,p_doc uuid) RETURNS jsonb LANGUAGE sql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$ SELECT public.sales_legacy_apply(p_actor,'invoice_resubmit',p_sale,jsonb_build_object('version',p_version,'invoiceReference',p_invoice,'invoiceDate',p_date::text,'amountCents',p_amount::text,'documentVersionId',p_doc)) $$;
REVOKE ALL ON FUNCTION public.sale_resubmit(uuid,uuid,integer,text,date,bigint,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.sale_resubmit(uuid,uuid,integer,text,date,bigint,uuid) TO shehnat_api_trade;
CREATE FUNCTION public.sale_receipt_submit(p_actor uuid,p_sale uuid,p_amount bigint,p_received timestamptz,p_account text,p_ref text,p_payer text,p_doc uuid,p_key text) RETURNS jsonb LANGUAGE sql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$ SELECT public.sales_legacy_apply(p_actor,'receipt',p_sale,jsonb_build_object('amountCents',p_amount::text,'receivedAt',p_received::text,'receivingAccountRef',p_account,'externalReference',p_ref,'payerName',p_payer,'documentVersionId',p_doc),p_key) $$;
REVOKE ALL ON FUNCTION public.sale_receipt_submit(uuid,uuid,bigint,timestamptz,text,text,text,uuid,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.sale_receipt_submit(uuid,uuid,bigint,timestamptz,text,text,text,uuid,text) TO shehnat_api_trade;
CREATE FUNCTION public.sale_receipt_correct(p_actor uuid,p_request uuid,p_version integer,p_doc uuid) RETURNS jsonb LANGUAGE sql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$ SELECT public.sales_legacy_apply(p_actor,'receipt_correct',p_request,jsonb_build_object('version',p_version,'documentVersionId',p_doc)) $$;
REVOKE ALL ON FUNCTION public.sale_receipt_correct(uuid,uuid,integer,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.sale_receipt_correct(uuid,uuid,integer,uuid) TO shehnat_api_trade;
CREATE FUNCTION public.sale_receipt_decide(p_actor uuid,p_request uuid,p_version integer,p_action text,p_reason text) RETURNS jsonb LANGUAGE sql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$ SELECT public.sales_legacy_apply(p_actor,'receipt_decision',p_request,jsonb_build_object('version',p_version,'action',p_action,'reason',p_reason)) $$;
REVOKE ALL ON FUNCTION public.sale_receipt_decide(uuid,uuid,integer,text,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.sale_receipt_decide(uuid,uuid,integer,text,text) TO shehnat_api_trade;
CREATE FUNCTION public.sale_shortfall_propose(p_actor uuid,p_sale uuid,p_version integer,p_reason text,p_doc uuid) RETURNS jsonb LANGUAGE sql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$ SELECT public.sales_legacy_apply(p_actor,'shortfall',p_sale,jsonb_build_object('version',p_version,'reason',p_reason,'documentVersionId',p_doc)) $$;
REVOKE ALL ON FUNCTION public.sale_shortfall_propose(uuid,uuid,integer,text,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.sale_shortfall_propose(uuid,uuid,integer,text,uuid) TO shehnat_api_trade;
CREATE FUNCTION public.sale_shortfall_decide(p_actor uuid,p_shortfall uuid,p_action text,p_reason text) RETURNS jsonb LANGUAGE sql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$ SELECT public.sales_legacy_apply(p_actor,'shortfall_decision',p_shortfall,jsonb_build_object('expectedStatus',CASE WHEN p_action='reopen' THEN 'approved' ELSE 'proposed' END,'action',p_action,'reason',p_reason)) $$;
REVOKE ALL ON FUNCTION public.sale_shortfall_decide(uuid,uuid,text,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.sale_shortfall_decide(uuid,uuid,text,text) TO shehnat_api_trade;
CREATE FUNCTION public.proceeds_propose(p_actor uuid,p_receipt uuid,p_expense uuid,p_amount bigint,p_reason text,p_doc uuid,p_key text) RETURNS jsonb LANGUAGE sql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$ SELECT public.sales_legacy_apply(p_actor,'reservation',p_expense,jsonb_build_object('receiptId',p_receipt,'amountCents',p_amount::text,'reason',p_reason,'documentVersionId',p_doc),p_key) $$;
REVOKE ALL ON FUNCTION public.proceeds_propose(uuid,uuid,uuid,bigint,text,uuid,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.proceeds_propose(uuid,uuid,uuid,bigint,text,uuid,text) TO shehnat_api_trade;
CREATE FUNCTION public.proceeds_decide(p_actor uuid,p_id uuid,p_version integer,p_action text,p_reason text) RETURNS jsonb LANGUAGE sql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$ SELECT public.sales_legacy_apply(p_actor,'reservation_decision',p_id,jsonb_build_object('version',p_version,'action',p_action,'reason',p_reason)) $$;
REVOKE ALL ON FUNCTION public.proceeds_decide(uuid,uuid,integer,text,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.proceeds_decide(uuid,uuid,integer,text,text) TO shehnat_api_trade;
COMMIT;
