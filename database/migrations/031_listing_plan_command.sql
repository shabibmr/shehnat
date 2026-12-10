BEGIN;
SET LOCAL search_path=public,pg_catalog;
CREATE FUNCTION trade_save_listing_plan(p_actor uuid,p_listing uuid,p_plan jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pid uuid; l public.listings%ROWTYPE; v uuid; sid uuid; stid uuid; stageid uuid; rev integer; sh jsonb; st jsonb; item jsonb; doc jsonb; req jsonb; i integer:=0; j integer; duration integer; cycle integer:=0; target bigint:=0; sale bigint:=0; minval bigint; tags integer[]; origin uuid; dest uuid; buyer uuid; cat uuid; ruleid uuid; totals record;
BEGIN
 SELECT p.id INTO pid FROM public.parties p JOIN public.users u ON u.id=p.user_id JOIN public.manager_profiles m ON m.party_id=p.id JOIN public.party_roles pr ON pr.party_id=p.id AND pr.role_code='manager' AND pr.status='active'
 WHERE u.id=p_actor AND u.account_type='customer' AND u.status='active' AND p.status='active' AND p.kyc_status='approved'
 AND EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id AND r.is_active JOIN public.role_permissions rp ON rp.role_id=r.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=u.id AND ur.revoked_at IS NULL AND pm.code='listing.create')
 AND NOT EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('listing_block','account_suspension') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL)
 FOR UPDATE OF p;
 IF NOT FOUND THEN RAISE EXCEPTION 'manager_required' USING ERRCODE='42501'; END IF;

 SELECT * INTO l FROM public.listings WHERE id=p_listing AND manager_party_id=pid FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF jsonb_typeof(p_plan) IS DISTINCT FROM 'object' OR octet_length(p_plan::text)>1048576 OR coalesce(p_plan->>'version','') !~ '^[0-9]{1,10}$' THEN RAISE EXCEPTION 'invalid_plan' USING ERRCODE='22023'; END IF;
 IF l.status<>'draft' OR l.version IS DISTINCT FROM (p_plan->>'version')::bigint THEN RAISE EXCEPTION 'stale_draft' USING ERRCODE='40001'; END IF;
 IF coalesce(length(btrim(p_plan->>'name')),0) NOT BETWEEN 1 AND 200 OR coalesce(length(btrim(p_plan->>'buyerName')),0) NOT BETWEEN 1 AND 200 OR coalesce(p_plan->>'managerCapitalPct','') !~ '^[0-9]{1,2}$' OR coalesce(p_plan->>'investorProfitPct','') !~ '^[0-9]{1,2}$' OR coalesce(p_plan->>'minimumInvestmentCents','') !~ '^(0|[1-9][0-9]{0,11})$' THEN RAISE EXCEPTION 'invalid_plan' USING ERRCODE='22023'; END IF;
 origin:=(p_plan->>'originCountryId')::uuid; dest:=(p_plan->>'destinationCountryId')::uuid; buyer:=(p_plan->>'buyerCountryId')::uuid; cat:=(p_plan->>'categoryId')::uuid; ruleid:=(p_plan->>'financialRuleVersionId')::uuid;
 IF origin=dest THEN RAISE EXCEPTION 'same_country' USING ERRCODE='23514'; END IF;
 IF EXISTS(SELECT 1 FROM unnest(ARRAY[origin,dest,buyer]) x(id) WHERE NOT EXISTS(SELECT 1 FROM public.countries c WHERE c.id=x.id AND c.is_active)) THEN RAISE EXCEPTION 'invalid_country' USING ERRCODE='23514'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.product_categories WHERE id=cat AND is_active) THEN RAISE EXCEPTION 'invalid_category' USING ERRCODE='23514'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.financial_rule_versions WHERE id=ruleid AND code='listing_settlement' AND status IN ('draft','approved')) THEN RAISE EXCEPTION 'invalid_rule' USING ERRCODE='23514'; END IF;
 IF jsonb_typeof(p_plan->'shipments') IS DISTINCT FROM 'array' OR jsonb_typeof(p_plan->'documentVersionIds') IS DISTINCT FROM 'array' THEN RAISE EXCEPTION 'invalid_plan' USING ERRCODE='22023'; END IF;
 IF jsonb_array_length(p_plan->'shipments') NOT BETWEEN 1 AND 20 OR jsonb_array_length(p_plan->'documentVersionIds')>20 THEN RAISE EXCEPTION 'invalid_plan' USING ERRCODE='22023'; END IF;
 FOR sh IN SELECT value FROM jsonb_array_elements(p_plan->'shipments') LOOP
 IF coalesce(length(btrim(sh->>'name')),0) NOT BETWEEN 1 AND 200 OR length(sh->>'containerDescription')>200 OR coalesce(sh->>'startDays','') !~ '^[0-9]{1,3}$' OR coalesce(sh->>'goodsCostCents','') !~ '^[1-9][0-9]{0,11}$' OR coalesce(sh->>'saleCents','') !~ '^[1-9][0-9]{0,11}$' OR jsonb_typeof(sh->'items') IS DISTINCT FROM 'array' OR jsonb_typeof(sh->'steps') IS DISTINCT FROM 'array' THEN RAISE EXCEPTION 'invalid_shipment_amount' USING ERRCODE='22023'; END IF;
 IF jsonb_array_length(sh->'items') NOT BETWEEN 1 AND 100 OR jsonb_array_length(sh->'steps') NOT BETWEEN 5 AND 100 OR (sh->>'startDays')::integer>365 THEN RAISE EXCEPTION 'invalid_plan' USING ERRCODE='22023'; END IF;
 target:=target+(sh->>'goodsCostCents')::bigint; sale:=sale+(sh->>'saleCents')::bigint; duration:=(sh->>'startDays')::integer; tags:=ARRAY[]::integer[];
 FOR item IN SELECT value FROM jsonb_array_elements(sh->'items') LOOP
 IF coalesce(length(btrim(item->>'description')),0) NOT BETWEEN 1 AND 300 OR coalesce(length(btrim(item->>'unit')),0) NOT BETWEEN 1 AND 40 OR coalesce(item->>'quantity','') !~ '^[0-9]{1,12}([.][0-9]{1,6})?$' THEN RAISE EXCEPTION 'invalid_plan' USING ERRCODE='22023'; END IF;
 IF (item->>'quantity')::numeric<=0 THEN RAISE EXCEPTION 'invalid_shipment_amount' USING ERRCODE='23514'; END IF;
 END LOOP;
 FOR st IN SELECT value FROM jsonb_array_elements(sh->'steps') LOOP
 IF coalesce(length(btrim(st->>'name')),0) NOT BETWEEN 1 AND 200 OR coalesce(st->>'ownerKind','') NOT IN ('manager','operations') OR coalesce(st->>'durationDays','') !~ '^[0-9]{1,3}$' OR coalesce(st->>'costCents','') !~ '^(0|[1-9][0-9]{0,11})$' OR jsonb_typeof(st->'verificationRequired') IS DISTINCT FROM 'boolean' OR jsonb_typeof(st->'requiredDocuments') IS DISTINCT FROM 'array' THEN RAISE EXCEPTION 'invalid_plan' USING ERRCODE='22023'; END IF;
 IF (st->>'durationDays')::integer>365 OR jsonb_array_length(st->'requiredDocuments')>20 THEN RAISE EXCEPTION 'invalid_plan' USING ERRCODE='22023'; END IF;
 IF st ? 'stageNo' THEN
 IF coalesce(st->>'stageNo','') !~ '^[1-5]$' THEN RAISE EXCEPTION 'missing_stage_tags' USING ERRCODE='23514'; END IF;
 tags:=array_append(tags,(st->>'stageNo')::integer);
 END IF;
 FOR req IN SELECT value FROM jsonb_array_elements(st->'requiredDocuments') LOOP
 IF jsonb_typeof(req) IS DISTINCT FROM 'string' OR length(btrim(req#>>'{}')) NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'invalid_plan' USING ERRCODE='22023'; END IF;
 END LOOP;
 target:=target+(st->>'costCents')::bigint; duration:=duration+(st->>'durationDays')::integer;
 END LOOP;
 IF NOT tags @> ARRAY[1,2,3,4,5] THEN RAISE EXCEPTION 'missing_stage_tags' USING ERRCODE='23514'; END IF;
 cycle:=greatest(cycle,duration);
 END LOOP;
 minval:=(p_plan->>'minimumInvestmentCents')::bigint;
 IF target NOT BETWEEN 100000 AND 1000000000 OR minval NOT BETWEEN 1 AND target OR cycle NOT BETWEEN 1 AND 365 THEN RAISE EXCEPTION 'invalid_plan_totals' USING ERRCODE='23514'; END IF;
 FOR doc IN SELECT value FROM jsonb_array_elements(p_plan->'documentVersionIds') LOOP
 PERFORM dv.id FROM public.document_versions dv JOIN public.documents d ON d.id=dv.document_id WHERE dv.id=(doc#>>'{}')::uuid AND d.owner_party_id=pid AND d.document_type='listing_evidence' AND d.status='active' AND dv.scan_status='clean' FOR SHARE OF dv,d;
 IF NOT FOUND THEN RAISE EXCEPTION 'invalid_evidence' USING ERRCODE='23514'; END IF;
 END LOOP;
 rev:=l.current_revision+1;
 INSERT INTO public.listing_versions(listing_id,revision,name,category_id,origin_country_id,destination_country_id,manager_capital_pct,investor_profit_pct,minimum_investment_cents,funding_target_cents,expected_sale_cents,cycle_days,financial_rule_version_id,terms_snapshot,created_by) VALUES(l.id,rev,p_plan->>'name',cat,origin,dest,(p_plan->>'managerCapitalPct')::integer,(p_plan->>'investorProfitPct')::integer,minval,target,sale,cycle,ruleid,'{"source":"manager_draft","planVersion":1}',p_actor) RETURNING id INTO v;
 UPDATE public.listings SET current_revision=rev,version=version+1 WHERE id=l.id;
 INSERT INTO public.listing_parties(listing_version_id,role_code,party_id) VALUES(v,'manager',pid);
 INSERT INTO public.listing_parties(listing_version_id,role_code,counterparty_name,country_id) VALUES(v,'buyer',p_plan->>'buyerName',buyer);
 FOR sh IN SELECT value FROM jsonb_array_elements(p_plan->'shipments') LOOP
 i:=i+1; j:=0;
 INSERT INTO public.shipments(listing_version_id,shipment_number,name,planned_start_days,expected_goods_cost_cents,expected_sale_cents,container_description) VALUES(v,i,sh->>'name',(sh->>'startDays')::integer,(sh->>'goodsCostCents')::bigint,(sh->>'saleCents')::bigint,sh->>'containerDescription') RETURNING id INTO sid;
 FOR item IN SELECT value FROM jsonb_array_elements(sh->'items') LOOP
 INSERT INTO public.shipment_items(shipment_id,description,quantity,unit) VALUES(sid,item->>'description',(item->>'quantity')::numeric,item->>'unit');
 END LOOP;
 FOR st IN SELECT value FROM jsonb_array_elements(sh->'steps') LOOP
 j:=j+1; stageid:=NULL;
 IF st ? 'stageNo' THEN SELECT id INTO STRICT stageid FROM public.shipment_stages WHERE stage_no=(st->>'stageNo')::integer; END IF;
 INSERT INTO public.shipment_steps(shipment_id,sequence_no,name,owner_kind,planned_duration_days,planned_cost_cents,stage_id,verification_required) VALUES(sid,j,st->>'name',st->>'ownerKind',(st->>'durationDays')::integer,(st->>'costCents')::bigint,stageid,(st->>'verificationRequired')::boolean) RETURNING id INTO stid;
 FOR req IN SELECT value FROM jsonb_array_elements(st->'requiredDocuments') LOOP
 INSERT INTO public.shipment_step_requirements(step_id,document_type) VALUES(stid,req#>>'{}');
 END LOOP;
 END LOOP;
 END LOOP;
 FOR doc IN SELECT value FROM jsonb_array_elements(p_plan->'documentVersionIds') LOOP
 INSERT INTO public.document_links(document_version_id,listing_version_id,purpose,linked_by) VALUES((doc#>>'{}')::uuid,v,'listing_evidence',p_actor);
 END LOOP;
 SELECT * INTO STRICT totals FROM public.listing_plan_totals WHERE listing_version_id=v;
 IF totals.calculated_target_cents<>target OR totals.calculated_sale_cents<>sale OR totals.calculated_cycle_days<>cycle THEN RAISE EXCEPTION 'plan totals mismatch'; END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','listing.plan_saved','listing',l.id,jsonb_build_object('revision',rev));
 RETURN jsonb_build_object('id',l.id,'revision',rev,'version',l.version+1,'totals',jsonb_build_object('target',target::text,'sale',sale::text,'cycle',cycle,'gross',(sale-target)::text));
END $$;
REVOKE ALL ON FUNCTION trade_save_listing_plan(uuid,uuid,jsonb) FROM PUBLIC;
COMMIT;
