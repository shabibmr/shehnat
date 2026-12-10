BEGIN;
ALTER TABLE public.expense_overrun_requests ADD COLUMN confirmed_quote text CHECK(confirmed_quote IS NULL OR confirmed_quote ~ '^[0-9a-f]{64}$');
CREATE FUNCTION public.overrun_quote_digest(p_snapshot jsonb) RETURNS text LANGUAGE sql IMMUTABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT encode(sha256(convert_to(p_snapshot::text,'UTF8')),'hex')
$$;
REVOKE ALL ON FUNCTION public.overrun_quote_digest(jsonb) FROM PUBLIC;
CREATE FUNCTION public.overrun_staff_capabilities(p_actor uuid) RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT jsonb_build_object('operations',EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles r ON r.id=ur.role_id AND r.is_active WHERE u.id=p_actor AND u.account_type='staff' AND u.status='active' AND r.code IN ('operations','owner')),'finance',public.treasury_staff(p_actor) AND EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id AND r.is_active JOIN public.role_permissions rp ON rp.role_id=r.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=p_actor AND ur.revoked_at IS NULL AND pm.code='treasury.manage'))
$$;
CREATE FUNCTION public.overrun_staff_discovery(p_actor uuid,p_offset integer) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE caps jsonb; items jsonb;
BEGIN
 caps:=public.overrun_staff_capabilities(p_actor);
 IF NOT ((caps->>'operations')::boolean OR (caps->>'finance')::boolean) THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF p_offset IS NULL OR p_offset NOT BETWEEN 0 AND 100000 THEN RAISE EXCEPTION 'invalid offset' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.listing_id,q.shipment_id),'[]'::jsonb) INTO items FROM
 (SELECT l.id listing_id,v.name listing_name,l.listing_number,s.id shipment_id,s.name shipment_name FROM public.listings l JOIN public.listing_versions v ON v.id=l.approved_version_id JOIN public.shipments s ON s.listing_version_id=v.id WHERE l.status='live' ORDER BY l.id,s.id OFFSET p_offset LIMIT 101) q;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(items)>100 THEN items-100 ELSE items END,'hasMore',jsonb_array_length(items)>100);
END $$;
CREATE OR REPLACE FUNCTION public.overrun_quote(p_actor uuid,p_expense uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $quote$
DECLARE manager uuid; sh uuid; q jsonb;
BEGIN
 SELECT e.shipment_id,l.manager_party_id INTO sh,manager FROM public.shipment_expenses e JOIN public.shipments s ON s.id=e.shipment_id JOIN public.listing_versions v ON v.id=s.listing_version_id JOIN public.listings l ON l.id=v.listing_id WHERE e.id=p_expense;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF public.treasury_staff(p_actor) THEN PERFORM public.treasury_require_permission(p_actor); ELSE PERFORM public.shipment_actor(p_actor,manager); END IF;
 q:=public.overrun_snapshot(p_expense);
 RETURN q||jsonb_build_object('quoteDigest',public.overrun_quote_digest(q),'shipmentId',sh,'canPropose',(public.overrun_staff_capabilities(p_actor)->>'operations')::boolean,'executionEnabled',public.overrun_funding_enabled() AND public.treasury_funding_enabled() AND public.internal_funding_enabled());
END $quote$;

CREATE OR REPLACE FUNCTION public.overrun_read(p_actor uuid,p_listing uuid,p_offset integer) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $read$
DECLARE l public.listings%ROWTYPE; items jsonb; initial numeric; total numeric; excess numeric; target numeric; summary jsonb;
BEGIN
 SELECT * INTO l FROM public.listings WHERE id=p_listing AND approved_version_id IS NOT NULL FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF public.treasury_staff(p_actor) THEN PERFORM public.treasury_require_permission(p_actor); ELSE PERFORM public.shipment_actor(p_actor,l.manager_party_id); END IF;
 IF p_offset IS NULL OR p_offset NOT BETWEEN 0 AND 100000 THEN RAISE EXCEPTION 'invalid offset' USING ERRCODE='22023'; END IF;
 initial:=public.initial_funded_capital(l.id);
 SELECT funding_target_cents INTO target FROM public.listing_versions WHERE id=l.approved_version_id;
 SELECT raised_cents-refunded_cents INTO total FROM public.listing_capital_summary WHERE listing_id=l.id;
 SELECT coalesce(sum(c.amount_cents-coalesce(r.amount_cents,0)),0) INTO excess FROM public.contributions c JOIN public.funding_requests f ON f.id=c.funding_request_id AND f.request_type='overrun_fill' LEFT JOIN public.contribution_refunds r ON r.contribution_id=c.id WHERE c.listing_id=l.id;
 SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY x.created_at DESC,x.id DESC),'[]'::jsonb) INTO items FROM
 (SELECT o.id,o.expense_id,e.shipment_id,(p_actor NOT IN (o.requested_by,e.created_by) AND (public.overrun_staff_capabilities(p_actor)->>'finance')::boolean) can_decide,o.version,o.status,o.amount_cents::text,o.budget_excess_cents::text,o.proceeds_cents::text,o.shortfall_cents::text,o.reason,o.evidence_version_id,o.created_at,o.decision_reason,c.id contribution_id,c.ledger_transaction_id journal_id FROM public.expense_overrun_requests o JOIN public.shipment_expenses e ON e.id=o.expense_id LEFT JOIN public.funding_requests f ON f.overrun_request_id=o.id LEFT JOIN public.contributions c ON c.funding_request_id=f.id WHERE o.listing_id=p_listing ORDER BY o.created_at DESC,o.id DESC OFFSET p_offset LIMIT 101) x;
 summary:=public.proceeds_read(p_actor,p_listing,0);
 RETURN jsonb_build_object('listingId',p_listing,'originalTargetCents',target::text,'initialCapitalCents',initial::text,'overrunCapitalCents',excess::text,'totalNetCapitalCents',total::text,'reconciliationStatus',CASE WHEN total=initial+excess AND summary->>'reconciliationStatus'='matched' THEN 'matched' ELSE 'mismatch' END,'expectedEscrowCents',summary->>'expectedEscrowCents','actualEscrowCents',summary->>'actualEscrowCents','items',CASE WHEN jsonb_array_length(items)>100 THEN items-100 ELSE items END,'hasMore',jsonb_array_length(items)>100,'executionEnabled',public.overrun_funding_enabled() AND public.treasury_funding_enabled() AND public.internal_funding_enabled());
END $read$;

REVOKE ALL ON FUNCTION public.overrun_staff_capabilities(uuid),public.overrun_staff_discovery(uuid,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.overrun_staff_capabilities(uuid),public.overrun_staff_discovery(uuid,integer) TO shehnat_api_trade;
CREATE FUNCTION public.overrun_propose_bound(p_actor uuid,p_expense uuid,p_version integer,p_reason text,p_doc uuid,p_key text,p_quote text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $propose$
DECLARE e public.shipment_expenses%ROWTYPE; l public.listings%ROWTYPE; o public.expense_overrun_requests%ROWTYPE; q jsonb; lid uuid;
BEGIN
 IF p_quote IS NULL OR p_quote !~ '^[0-9a-f]{64}$' OR p_version IS NULL OR p_version<1 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 OR p_key IS NULL OR p_key !~ '^[A-Za-z0-9_.:-]{1,100}$' THEN RAISE EXCEPTION 'invalid overrun request' USING ERRCODE='22023'; END IF;
 SELECT * INTO e FROM public.shipment_expenses WHERE id=p_expense;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 lid:=public.expense_context(e.shipment_id);
 SELECT * INTO l FROM public.listings WHERE id=lid;
 IF public.shipment_actor(p_actor,l.manager_party_id)<>'operations' THEN RAISE EXCEPTION 'operations required' USING ERRCODE='42501'; END IF;
 SELECT * INTO o FROM public.expense_overrun_requests WHERE requested_by=p_actor AND request_key=p_key;
 IF FOUND THEN
 IF o.expense_id<>p_expense OR o.expense_version<>p_version OR o.reason<>btrim(p_reason) OR o.evidence_version_id IS DISTINCT FROM p_doc OR o.confirmed_quote IS DISTINCT FROM p_quote THEN RAISE EXCEPTION 'overrun idempotency conflict' USING ERRCODE='40001'; END IF;
 RETURN jsonb_build_object('id',o.id,'status',o.status,'version',o.version,'shortfallCents',o.shortfall_cents::text,'replayed',true);
 END IF;
 q:=public.overrun_snapshot(e.id);
 IF public.overrun_quote_digest(q) IS DISTINCT FROM p_quote OR (q->>'expenseVersion')::integer<>p_version THEN RAISE EXCEPTION 'stale expense' USING ERRCODE='40001'; END IF;
 PERFORM public.sale_evidence_check(e.shipment_id,p_doc,'proceeds_evidence');
 IF (q->>'budgetExcessCents')::bigint=0 AND (q->>'shortfallCents')::bigint=0 THEN RAISE EXCEPTION 'no overrun authorization required' USING ERRCODE='23514'; END IF;
 INSERT INTO public.expense_overrun_requests(listing_id,listing_version_id,expense_id,expense_version,amount_cents,budget_excess_cents,proceeds_cents,shortfall_cents,evidence_version_id,reason,requested_by,request_key,confirmed_quote) VALUES(lid,l.approved_version_id,e.id,p_version,(q->>'amountCents')::bigint,(q->>'budgetExcessCents')::bigint,(q->>'proceedsCents')::bigint,(q->>'shortfallCents')::bigint,p_doc,btrim(p_reason),p_actor,p_key,p_quote) RETURNING * INTO o;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','overrun.propose','expense_overrun',o.id,q);
 RETURN jsonb_build_object('id',o.id,'status',o.status,'version',o.version,'shortfallCents',o.shortfall_cents::text,'replayed',false);
END $propose$;
REVOKE ALL ON FUNCTION public.overrun_propose_bound(uuid,uuid,integer,text,uuid,text,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.overrun_propose_bound(uuid,uuid,integer,text,uuid,text,text) TO shehnat_api_trade;
REVOKE EXECUTE ON FUNCTION public.overrun_propose(uuid,uuid,integer,text,uuid,text) FROM shehnat_api_trade;

-- Durable, actor-scoped commands. Preparation commits independently of execution.
CREATE TABLE public.overrun_command_journal (
 id uuid PRIMARY KEY DEFAULT uuidv7(),
 actor_id uuid NOT NULL REFERENCES public.users(id),
 command_key text NOT NULL CHECK(command_key ~ '^[A-Za-z0-9_.:-]{1,100}$'),
 kind text NOT NULL CHECK(kind IN ('proposal','decision')),
 target_id uuid NOT NULL,
 payload jsonb NOT NULL,
 created_at timestamptz NOT NULL DEFAULT now(),
 outcome jsonb,
 completed_at timestamptz,
 version integer NOT NULL DEFAULT 1 CHECK(version IN (1,2)),
 UNIQUE(actor_id,command_key),
 CHECK((outcome IS NULL)=(completed_at IS NULL) AND version=CASE WHEN outcome IS NULL THEN 1 ELSE 2 END)
);
CREATE UNIQUE INDEX overrun_one_pending_intent ON public.overrun_command_journal(actor_id,kind,target_id) WHERE outcome IS NULL;
ALTER TABLE public.overrun_command_journal ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.overrun_command_journal FROM PUBLIC;
CREATE FUNCTION public.overrun_command_guard() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF TG_OP='DELETE' THEN RAISE EXCEPTION 'command history immutable'; END IF;
 IF OLD.outcome IS NOT NULL OR NEW.outcome IS NULL OR NEW.completed_at IS NULL OR NEW.version<>OLD.version+1 OR (to_jsonb(NEW)-'outcome'-'completed_at'-'version') IS DISTINCT FROM (to_jsonb(OLD)-'outcome'-'completed_at'-'version') THEN RAISE EXCEPTION 'command intent immutable'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER immutable_overrun_command BEFORE UPDATE OR DELETE ON public.overrun_command_journal FOR EACH ROW EXECUTE FUNCTION public.overrun_command_guard();
CREATE FUNCTION public.overrun_command_prepare(p_actor uuid,p_key text,p_kind text,p_target uuid,p_payload jsonb) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE caps jsonb; j public.overrun_command_journal%ROWTYPE; e public.shipment_expenses%ROWTYPE; o public.expense_overrun_requests%ROWTYPE;
BEGIN
 caps:=public.overrun_staff_capabilities(p_actor);
 IF p_kind='proposal' THEN
 IF NOT (caps->>'operations')::boolean THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 SELECT * INTO e FROM public.shipment_expenses WHERE id=p_target;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF jsonb_typeof(p_payload) IS DISTINCT FROM 'object' OR NOT (p_payload ?& ARRAY['expenseVersion','reason','documentVersionId','quoteDigest']) OR (p_payload-ARRAY['expenseVersion','reason','documentVersionId','quoteDigest'])<>'{}'::jsonb OR coalesce(p_payload->>'quoteDigest','') !~ '^[0-9a-f]{64}$' THEN RAISE EXCEPTION 'invalid intent' USING ERRCODE='22023'; END IF;
 ELSIF p_kind='decision' THEN
 IF NOT (caps->>'finance')::boolean THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 SELECT * INTO o FROM public.expense_overrun_requests WHERE id=p_target;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO STRICT e FROM public.shipment_expenses WHERE id=o.expense_id;
 IF p_actor IN(o.requested_by,e.created_by) THEN RAISE EXCEPTION 'independent finance required' USING ERRCODE='42501'; END IF;
 IF jsonb_typeof(p_payload) IS DISTINCT FROM 'object' OR NOT (p_payload ?& ARRAY['version','action','reason']) OR (p_payload-ARRAY['version','action','reason'])<>'{}'::jsonb OR coalesce(p_payload->>'action','') NOT IN ('approve','reject','cancel','execute') THEN RAISE EXCEPTION 'invalid intent' USING ERRCODE='22023'; END IF;
 ELSE RAISE EXCEPTION 'invalid intent' USING ERRCODE='22023';
 END IF;
 IF p_key IS NULL OR p_key !~ '^[A-Za-z0-9_.:-]{1,100}$' OR length(btrim(coalesce(p_payload->>'reason',''))) NOT BETWEEN 1 AND 1000 OR coalesce(p_payload->>CASE WHEN p_kind='proposal' THEN 'expenseVersion' ELSE 'version' END,'') !~ '^[1-9][0-9]{0,8}$' THEN RAISE EXCEPTION 'invalid intent' USING ERRCODE='22023'; END IF;
 IF p_kind='proposal' THEN PERFORM public.sale_evidence_check(e.shipment_id,(p_payload->>'documentVersionId')::uuid,'proceeds_evidence'); END IF;
 INSERT INTO public.overrun_command_journal(actor_id,command_key,kind,target_id,payload) VALUES(p_actor,p_key,p_kind,p_target,p_payload) ON CONFLICT(actor_id,command_key) DO NOTHING;
 SELECT * INTO STRICT j FROM public.overrun_command_journal WHERE actor_id=p_actor AND command_key=p_key;
 IF j.kind IS DISTINCT FROM p_kind OR j.target_id IS DISTINCT FROM p_target OR j.payload IS DISTINCT FROM p_payload THEN RAISE EXCEPTION 'command key conflict' USING ERRCODE='40001'; END IF;
 RETURN jsonb_build_object('id',j.id,'outcome',j.outcome);
END $$;
CREATE FUNCTION public.overrun_command_run(p_actor uuid,p_id uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE j public.overrun_command_journal%ROWTYPE; caps jsonb; result jsonb;
BEGIN
 SELECT * INTO j FROM public.overrun_command_journal WHERE id=p_id AND actor_id=p_actor FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 caps:=public.overrun_staff_capabilities(p_actor);
 IF (j.kind='proposal' AND NOT (caps->>'operations')::boolean) OR (j.kind='decision' AND NOT (caps->>'finance')::boolean) THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF j.outcome->>'status'='abandoned' THEN RAISE EXCEPTION 'command abandoned' USING ERRCODE='40001'; END IF;
 IF j.outcome IS NOT NULL THEN RETURN j.outcome||jsonb_build_object('replayed',true); END IF;
 IF j.kind='proposal' THEN
 result:=public.overrun_propose_bound(p_actor,j.target_id,(j.payload->>'expenseVersion')::integer,j.payload->>'reason',(j.payload->>'documentVersionId')::uuid,j.command_key,j.payload->>'quoteDigest');
 ELSE
 result:=public.overrun_decide(p_actor,j.target_id,(j.payload->>'version')::integer,j.payload->>'action',j.payload->>'reason');
 END IF;
 UPDATE public.overrun_command_journal SET outcome=result,completed_at=now(),version=version+1 WHERE id=j.id;
 RETURN result;
END $$;
CREATE FUNCTION public.overrun_command_list(p_actor uuid,p_offset integer) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE caps jsonb; items jsonb;
BEGIN
 caps:=public.overrun_staff_capabilities(p_actor);
 IF NOT ((caps->>'operations')::boolean OR (caps->>'finance')::boolean) THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF p_offset IS NULL OR p_offset NOT BETWEEN 0 AND 100000 THEN RAISE EXCEPTION 'invalid offset' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.created_at DESC,q.id DESC),'[]'::jsonb) INTO items FROM (SELECT id,kind,target_id,payload,created_at,outcome,completed_at,version FROM public.overrun_command_journal WHERE actor_id=p_actor AND ((kind='proposal' AND (caps->>'operations')::boolean) OR (kind='decision' AND (caps->>'finance')::boolean)) ORDER BY created_at DESC,id DESC OFFSET p_offset LIMIT 101) q;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(items)>100 THEN items-100 ELSE items END,'hasMore',jsonb_array_length(items)>100);
END $$;
REVOKE EXECUTE ON FUNCTION public.overrun_propose_bound(uuid,uuid,integer,text,uuid,text,text),public.overrun_decide(uuid,uuid,integer,text,text) FROM shehnat_api_trade;
REVOKE ALL ON FUNCTION public.overrun_command_guard(),public.overrun_command_prepare(uuid,text,text,uuid,jsonb),public.overrun_command_run(uuid,uuid),public.overrun_command_list(uuid,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.overrun_command_prepare(uuid,text,text,uuid,jsonb),public.overrun_command_run(uuid,uuid),public.overrun_command_list(uuid,integer) TO shehnat_api_trade;

CREATE FUNCTION public.overrun_command_abandon(p_actor uuid,p_id uuid,p_version integer,p_reason text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE j public.overrun_command_journal%ROWTYPE; caps jsonb; result jsonb;
BEGIN
 IF p_version IS NULL OR p_version<>1 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid abandonment' USING ERRCODE='22023'; END IF;
 SELECT * INTO j FROM public.overrun_command_journal WHERE id=p_id AND actor_id=p_actor FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 caps:=public.overrun_staff_capabilities(p_actor);
 IF (j.kind='proposal' AND NOT (caps->>'operations')::boolean) OR (j.kind='decision' AND NOT (caps->>'finance')::boolean) THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF j.outcome->>'status'='abandoned' AND j.version=p_version+1 AND j.outcome->>'reason'=btrim(p_reason) THEN RETURN j.outcome||jsonb_build_object('replayed',true); END IF;
 IF j.outcome IS NOT NULL OR j.version<>p_version THEN RAISE EXCEPTION 'command already resolved' USING ERRCODE='40001'; END IF;
 result:=jsonb_build_object('id',j.id,'status','abandoned','reason',btrim(p_reason),'version',j.version+1,'replayed',false);
 UPDATE public.overrun_command_journal SET outcome=result,completed_at=now(),version=version+1 WHERE id=j.id;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','overrun.command_abandon','overrun_command',j.id,jsonb_build_object('reason',btrim(p_reason),'version',j.version+1));
 RETURN result;
END $$;
REVOKE ALL ON FUNCTION public.overrun_command_abandon(uuid,uuid,integer,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.overrun_command_abandon(uuid,uuid,integer,text) TO shehnat_api_trade;
COMMIT;
