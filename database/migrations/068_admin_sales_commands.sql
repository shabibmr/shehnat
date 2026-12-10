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
 INSERT INTO public.sales_command_journal(actor_id,command_key,kind,target_id,payload) VALUES(p_actor,p_key,p_kind,p_target,p) ON CONFLICT(actor_id,command_key) DO NOTHING;
 SELECT * INTO STRICT j FROM public.sales_command_journal WHERE actor_id=p_actor AND command_key=p_key;
 IF j.kind IS DISTINCT FROM p_kind OR j.target_id IS DISTINCT FROM p_target OR j.payload IS DISTINCT FROM p THEN RAISE EXCEPTION 'command conflict' USING ERRCODE='40001'; END IF;
 RETURN jsonb_build_object('id',j.id,'outcome',j.outcome);
END $$;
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
 CASE j.kind WHEN 'invoice' THEN result:=public.sale_propose(p_actor,j.target_id,p->>'invoiceReference',(p->>'invoiceDate')::date,(p->>'amountCents')::bigint,(p->>'documentVersionId')::uuid);
 WHEN 'invoice_confirm' THEN result:=public.sale_confirm(p_actor,j.target_id,(p->>'version')::integer,p->>'reason');
 WHEN 'invoice_return' THEN result:=public.sale_return(p_actor,j.target_id,(p->>'version')::integer,p->>'reason');
 WHEN 'invoice_resubmit' THEN result:=public.sale_resubmit(p_actor,j.target_id,(p->>'version')::integer,p->>'invoiceReference',(p->>'invoiceDate')::date,(p->>'amountCents')::bigint,(p->>'documentVersionId')::uuid);
 WHEN 'receipt' THEN result:=public.sale_receipt_submit(p_actor,j.target_id,(p->>'amountCents')::bigint,(p->>'receivedAt')::timestamptz,p->>'receivingAccountRef',p->>'externalReference',p->>'payerName',(p->>'documentVersionId')::uuid,j.command_key);
 WHEN 'receipt_correct' THEN result:=public.sale_receipt_correct(p_actor,j.target_id,(p->>'version')::integer,(p->>'documentVersionId')::uuid);
 WHEN 'receipt_decision' THEN result:=public.sale_receipt_decide(p_actor,j.target_id,(p->>'version')::integer,p->>'action',p->>'reason');
 WHEN 'shortfall' THEN result:=public.sale_shortfall_propose(p_actor,j.target_id,(p->>'version')::integer,p->>'reason',(p->>'documentVersionId')::uuid);
 WHEN 'shortfall_decision' THEN result:=public.sale_shortfall_decide(p_actor,j.target_id,p->>'action',p->>'reason');
 WHEN 'reservation' THEN result:=public.proceeds_propose(p_actor,(p->>'receiptId')::uuid,j.target_id,(p->>'amountCents')::bigint,p->>'reason',(p->>'documentVersionId')::uuid,j.command_key);
 WHEN 'reservation_decision' THEN result:=public.proceeds_decide(p_actor,j.target_id,(p->>'version')::integer,p->>'action',p->>'reason'); END CASE;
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
COMMIT;
