BEGIN;
CREATE OR REPLACE FUNCTION execute_overdue_treasury(p_request uuid,p_actor uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE f public.funding_requests%ROWTYPE; w uuid; esc uuid; jid uuid; cid uuid;
BEGIN
 IF NOT public.internal_funding_enabled() OR NOT public.treasury_funding_enabled() THEN RAISE EXCEPTION 'treasury execution disabled'; END IF;
 PERFORM public.treasury_require_permission(p_actor);
 SELECT * INTO f FROM public.funding_requests WHERE id=p_request FOR UPDATE;
 IF NOT FOUND OR f.request_type<>'overdue_fill' THEN RAISE EXCEPTION 'overdue request required'; END IF;
 IF f.status='executed' THEN SELECT id,ledger_transaction_id INTO cid,jid FROM public.contributions WHERE funding_request_id=f.id; RETURN jsonb_build_object('contributionId',cid,'journalId',jid,'replayed',true); END IF;
 IF f.status<>'approved' OR f.requested_by=p_actor OR NOT EXISTS(SELECT 1 FROM public.approval_requests WHERE id=f.approval_request_id AND status='approved') THEN RAISE EXCEPTION 'independent approved treasury request required'; END IF;
 PERFORM public.treasury_validate_overdue(f.listing_id,f.listing_version_id,f.amount_cents);
 SELECT id INTO w FROM public.ledger_accounts WHERE kind='treasury';
 SELECT id INTO esc FROM public.ledger_accounts WHERE kind='escrow' AND listing_id=f.listing_id;
 IF w IS NULL OR esc IS NULL THEN RAISE EXCEPTION 'treasury accounts missing'; END IF;
 jid:=public.ledger_post('listing_treasury_funding','treasury:'||f.id,jsonb_build_array(jsonb_build_object('account_id',w,'amount_cents',(-f.amount_cents)::text),jsonb_build_object('account_id',esc,'amount_cents',f.amount_cents::text)),f.id::text,NULL,p_actor);
 INSERT INTO public.contributions(listing_id,listing_version_id,source,funding_request_id,source_account_id,amount_cents,ledger_transaction_id,created_by) VALUES(f.listing_id,f.listing_version_id,'treasury',f.id,w,f.amount_cents,jid,p_actor) RETURNING id INTO cid;
 UPDATE public.funding_requests SET status='executed' WHERE id=f.id;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','treasury.execute','funding_request',f.id);
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,payload) VALUES('listing.funded','listing',f.listing_id,'contribution:'||cid,jsonb_build_object('contributionId',cid,'fullyFunded',true));
 RETURN jsonb_build_object('contributionId',cid,'journalId',jid,'replayed',false);
END $$;
CREATE OR REPLACE FUNCTION treasury_review_request(p_actor uuid,p_request uuid,p_version integer,p_action text,p_assignee uuid,p_reason text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE r public.approval_requests%ROWTYPE; result jsonb;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_version IS NULL OR p_version<1 OR p_action IS NULL OR p_action NOT IN ('assign','unassign','approve','reject','return') OR (p_action='assign')<>(p_assignee IS NOT NULL) OR length(p_reason)>1000 OR (p_action IN ('reject','return') AND nullif(btrim(p_reason),'') IS NULL) THEN RAISE EXCEPTION 'invalid treasury action' USING ERRCODE='22023'; END IF;
 SELECT ar.* INTO r FROM public.approval_requests ar JOIN public.funding_requests f ON f.approval_request_id=ar.id WHERE f.id=p_request AND f.request_type='overdue_fill' AND ar.subject_type='treasury_funding' FOR UPDATE OF ar;
 IF NOT FOUND THEN RAISE EXCEPTION 'treasury request not found' USING ERRCODE='P0002'; END IF;
 IF r.status<>'pending' OR r.version IS DISTINCT FROM p_version THEN RAISE EXCEPTION 'stale treasury version' USING ERRCODE='40001'; END IF;
 IF NOT public.common_can_review(p_actor,r.current_step_id) OR p_actor=r.requested_by THEN RAISE EXCEPTION 'independent reviewer required' USING ERRCODE='42501'; END IF;
 IF p_action='assign' THEN PERFORM public.treasury_require_permission(p_assignee); IF p_assignee=r.requested_by OR NOT public.common_can_review(p_assignee,r.current_step_id) THEN RAISE EXCEPTION 'maker cannot be assignee' USING ERRCODE='42501'; END IF; END IF;
 INSERT INTO public.approval_actions(request_id,workflow_id,step_id,actor_id,action,assignee_id,reason) VALUES(r.id,r.workflow_id,r.current_step_id,p_actor,p_action,p_assignee,p_reason);
 SELECT jsonb_build_object('status',f.status,'version',ar.version,'assigned_to',ar.assigned_to) INTO result FROM public.funding_requests f JOIN public.approval_requests ar ON ar.id=f.approval_request_id WHERE f.id=p_request;
 RETURN result;
END $$;
-- Release an approved reservation only when no execution occurred.
-- A replacement request requires independent approval from the beginning.
CREATE OR REPLACE FUNCTION public.guard_treasury_request() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF TG_OP='UPDATE' AND OLD.request_type='overdue_fill' AND OLD.status='approved' AND NEW.status='cancelled' AND (to_jsonb(NEW)-'status') IS NOT DISTINCT FROM (to_jsonb(OLD)-'status') AND NOT EXISTS(SELECT 1 FROM public.contributions WHERE funding_request_id=OLD.id) THEN RETURN NEW; END IF;
 IF TG_OP='INSERT' THEN
 IF NEW.status<>'proposed' OR NEW.approval_request_id IS NOT NULL THEN RAISE EXCEPTION 'invalid initial funding request'; END IF;
 IF NEW.request_type='overdue_fill' THEN
 IF NOT treasury_staff(NEW.requested_by) THEN RAISE EXCEPTION 'finance staff required'; END IF;
 PERFORM treasury_validate_overdue(NEW.listing_id,NEW.listing_version_id,NEW.amount_cents);
 END IF;
 RETURN NEW;
 END IF;
 IF (to_jsonb(NEW)-'status'-'approval_request_id') IS DISTINCT FROM (to_jsonb(OLD)-'status'-'approval_request_id') THEN RAISE EXCEPTION 'funding request immutable'; END IF;
 IF OLD.request_type<>'overdue_fill' THEN RAISE EXCEPTION 'other treasury flows disabled'; END IF;
 IF OLD.approval_request_id IS NOT NULL AND NEW.approval_request_id IS DISTINCT FROM OLD.approval_request_id THEN RAISE EXCEPTION 'approval link immutable'; END IF;
 IF NEW.approval_request_id IS NULL OR NOT EXISTS(SELECT 1 FROM public.approval_requests r JOIN public.approval_subjects s ON s.id=r.subject_id WHERE r.id=NEW.approval_request_id AND s.funding_request_id=NEW.id AND r.subject_type='treasury_funding') THEN RAISE EXCEPTION 'typed approval link required'; END IF;
 IF OLD.status='proposed' AND NEW.status='proposed' AND OLD.approval_request_id IS NULL THEN RETURN NEW; END IF;
 IF OLD.status='proposed' AND NEW.status='approved' AND EXISTS(SELECT 1 FROM public.approval_requests WHERE id=NEW.approval_request_id AND status='approved') THEN RETURN NEW; END IF;
 IF OLD.status='proposed' AND NEW.status='rejected' AND EXISTS(SELECT 1 FROM public.approval_requests WHERE id=NEW.approval_request_id AND status IN ('rejected','returned','cancelled')) THEN RETURN NEW; END IF;
 IF OLD.status='approved' AND NEW.status='executed' AND EXISTS(SELECT 1 FROM public.contributions WHERE funding_request_id=NEW.id AND source='treasury' AND amount_cents=NEW.amount_cents) THEN RETURN NEW; END IF;
 RAISE EXCEPTION 'invalid treasury state transition';
END $$;
CREATE FUNCTION public.treasury_cancel_approved(p_actor uuid,p_request uuid,p_version integer,p_reason text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE f public.funding_requests%ROWTYPE; r public.approval_requests%ROWTYPE;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner_required' USING ERRCODE='42501'; END IF;
 IF p_version IS NULL OR p_version<1 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid cancellation' USING ERRCODE='22023'; END IF;
 SELECT * INTO f FROM public.funding_requests WHERE id=p_request AND request_type='overdue_fill' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO r FROM public.approval_requests WHERE id=f.approval_request_id;
 IF f.status<>'approved' OR r.status IS DISTINCT FROM 'approved' OR r.version IS DISTINCT FROM p_version OR EXISTS(SELECT 1 FROM public.contributions WHERE funding_request_id=f.id) THEN RAISE EXCEPTION 'stale treasury request' USING ERRCODE='40001'; END IF;
 UPDATE public.funding_requests SET status='cancelled' WHERE id=f.id;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','treasury.cancel','funding_request',f.id,jsonb_build_object('reason',btrim(p_reason),'approvalRequestId',r.id,'approvalVersion',r.version));
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key) VALUES('treasury.cancelled','funding_request',f.id,'treasury:'||f.id||':cancelled');
 RETURN jsonb_build_object('id',f.id,'status','cancelled','version',r.version);
END $$;
REVOKE ALL ON FUNCTION public.treasury_cancel_approved(uuid,uuid,integer,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.treasury_cancel_approved(uuid,uuid,integer,text) TO shehnat_api_trade;
CREATE FUNCTION public.treasury_request_detail(p_actor uuid,p_request uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE f public.funding_requests%ROWTYPE; r public.approval_requests%ROWTYPE; items jsonb; remaining numeric; bal numeric; c_id uuid; j_id uuid;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 SELECT * INTO f FROM public.funding_requests WHERE id=p_request AND request_type='overdue_fill';
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO r FROM public.approval_requests WHERE id=f.approval_request_id;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.created_at DESC,q.id DESC),'[]'::jsonb) INTO items FROM (SELECT id,actor_id,action,assignee_id,reason,created_at FROM public.approval_actions WHERE request_id=r.id ORDER BY created_at DESC,id DESC LIMIT 101) q;
 SELECT greatest(v.funding_target_cents-s.raised_cents,0) INTO remaining FROM public.listing_versions v JOIN public.listing_capital_summary s ON s.listing_id=v.listing_id WHERE v.id=f.listing_version_id;
 SELECT b.balance_cents INTO bal FROM public.ledger_accounts a JOIN public.ledger_balances b ON b.account_id=a.id WHERE a.kind='treasury';
 SELECT id,ledger_transaction_id INTO c_id,j_id FROM public.contributions WHERE funding_request_id=f.id;
 RETURN jsonb_build_object('id',f.id,'listingId',f.listing_id,'status',f.status,'approvalStatus',r.status,'version',r.version,'amountCents',f.amount_cents::text,'remainingCents',remaining::text,'treasuryBalanceCents',bal::text,'amountStillMatches',remaining=f.amount_cents,'hasSufficientBalance',coalesce(bal>=f.amount_cents,false),'executionEnabled',public.internal_funding_enabled() AND public.treasury_funding_enabled(),'contributionId',c_id,'journalId',j_id,'history',CASE WHEN jsonb_array_length(items)>100 THEN items-100 ELSE items END,'hasMore',jsonb_array_length(items)>100,'canCancel',public.common_is_owner(p_actor) AND f.status='approved');
END $$;
REVOKE ALL ON FUNCTION public.treasury_request_detail(uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.treasury_request_detail(uuid,uuid) TO shehnat_api_trade;
COMMIT;
