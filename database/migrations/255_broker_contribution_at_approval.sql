BEGIN;
SET LOCAL search_path=public,pg_catalog;

-- ADR 0026: approving a listing opens its escrow and moves the Broker contribution
-- Wallet -> Escrow in the same transaction, so the listing goes straight to live.
-- A short wallet returns the listing instead. While internal funding is switched off
-- nothing moves and the listing waits in approved, as before.

-- A distinct SQLSTATE lets the decision command tell a short wallet from any other refusal.
CREATE FUNCTION public.listing_collect_broker_contribution(p_listing uuid,p_reviewer uuid) RETURNS void
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE l public.listings%ROWTYPE; v public.listing_versions%ROWTYPE; broker uuid; due bigint; available numeric; result jsonb;
BEGIN
 IF NOT public.internal_funding_enabled() THEN RETURN; END IF;
 SELECT * INTO STRICT l FROM public.listings WHERE id=p_listing FOR UPDATE;
 -- A granted Deposit waiver has already funded the stand-in and made the listing live.
 IF l.status<>'approved' THEN RETURN; END IF;
 SELECT * INTO STRICT v FROM public.listing_versions WHERE id=l.approved_version_id;
 SELECT user_id INTO STRICT broker FROM public.parties WHERE id=l.manager_party_id FOR UPDATE;
 due:=ceil(v.funding_target_cents::numeric*v.manager_capital_pct/100);
 SELECT coalesce(sum(balance_cents),0) INTO available FROM public.ledger_balances WHERE party_id=l.manager_party_id AND kind='wallet';
 IF available<due THEN RAISE EXCEPTION 'broker_wallet_short' USING ERRCODE='SHW01',DETAIL=(due-available)::text; END IF;
 -- The Deal Broker's own funding command, so every wallet, KYC, country and restriction check still applies.
 result:=public.fund_listing(l.id,broker,'manager',due,'approval:'||v.id);
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
 VALUES(p_reviewer,'user','listing.contribution_collected','listing',l.id,jsonb_build_object('contributionId',result->>'contributionId','amountCents',due::text));
END $$;
REVOKE ALL ON FUNCTION public.listing_collect_broker_contribution(uuid,uuid) FROM PUBLIC;

-- Add one call to the approval trigger (063) after the waiver stand-in.
DO $compose$
DECLARE src text:=pg_get_functiondef('public.common_apply_approval_action()'::regprocedure);
 anchor text:='PERFORM public.shareholder_execute_stand_in(l.id,NEW.actor_id);';
BEGIN
 IF array_length(string_to_array(src,anchor),1) IS DISTINCT FROM 2 THEN RAISE EXCEPTION 'approval trigger changed; reconcile this migration'; END IF;
 EXECUTE replace(src,anchor,anchor||chr(10)||'     PERFORM public.listing_collect_broker_contribution(l.id,NEW.actor_id);');
END $compose$;

-- 044 command; an approval that finds the wallet short becomes a return.
CREATE OR REPLACE FUNCTION public.listing_decide_review(p_actor uuid,p_request uuid,p_version integer,p_action text,p_reason text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE r public.approval_requests%ROWTYPE; l public.listings%ROWTYPE; lv public.listing_versions%ROWTYPE; s public.approval_workflow_steps%ROWTYPE; short text;
BEGIN
 IF p_action IS NULL OR p_action NOT IN ('approve','reject','return') OR p_version IS NULL OR p_version<1 OR length(p_reason)>1000 OR (p_action<>'approve' AND length(btrim(coalesce(p_reason,'')))=0) THEN RAISE EXCEPTION 'invalid listing decision' USING ERRCODE='22023'; END IF;
 SELECT * INTO r FROM public.approval_requests WHERE id=p_request AND subject_type='listing_review' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'listing review not found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO STRICT s FROM public.approval_workflow_steps WHERE id=r.current_step_id;
 IF NOT public.common_can_review(p_actor,s.id) OR (r.assigned_to IS DISTINCT FROM p_actor AND NOT (public.common_is_owner(p_actor) AND s.allow_owner_override)) THEN RAISE EXCEPTION 'assigned reviewer required' USING ERRCODE='42501'; END IF;
 IF r.status<>'pending' OR r.version IS DISTINCT FROM p_version THEN RAISE EXCEPTION 'stale listing review' USING ERRCODE='40001'; END IF;
 SELECT v.* INTO STRICT lv FROM public.approval_subjects sub JOIN public.listing_versions v ON v.id=sub.listing_version_id WHERE sub.id=r.subject_id;
 SELECT * INTO STRICT l FROM public.listings WHERE id=lv.listing_id FOR UPDATE;
 IF l.status<>'in_review' OR l.current_revision<>lv.revision THEN RAISE EXCEPTION 'stale listing revision' USING ERRCODE='40001'; END IF;
 -- Existing approval triggers remain authoritative for maker-checker, rule,
 -- market, exposure, eligibility, escrow and audit checks.
 BEGIN
  INSERT INTO public.approval_actions(request_id,workflow_id,step_id,actor_id,action,reason)
  VALUES(r.id,r.workflow_id,r.current_step_id,p_actor,p_action,p_reason);
 EXCEPTION WHEN SQLSTATE 'SHW01' THEN
  -- The whole approval, escrow included, is rolled back before the return is recorded.
  GET STACKED DIAGNOSTICS short=PG_EXCEPTION_DETAIL;
  INSERT INTO public.approval_actions(request_id,workflow_id,step_id,actor_id,action,reason)
  VALUES(r.id,r.workflow_id,r.current_step_id,p_actor,'return','Returned automatically: the Deal Broker wallet does not cover the Broker contribution.');
  INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
  VALUES(NULL,'system','listing.returned_wallet_short','listing',l.id,jsonb_build_object('listingVersionId',lv.id,'shortCents',short));
 END;
 SELECT * INTO STRICT r FROM public.approval_requests WHERE id=p_request;
 SELECT * INTO STRICT l FROM public.listings WHERE id=lv.listing_id;
 RETURN jsonb_build_object('status',r.status,'version',r.version,'listingStatus',l.status,'listingVersion',l.version,'walletShortCents',short);
END $$;

-- The Deal Broker sees how much is missing; reviewer notes stay internal.
DO $compose$
DECLARE src text:=pg_get_functiondef('public.trade_own_lifecycle(uuid,uuid,integer)'::regprocedure); anchor text:='''depositDeadline'',';
BEGIN
 IF array_length(string_to_array(src,anchor),1) IS DISTINCT FROM 2 THEN RAISE EXCEPTION 'lifecycle read changed; reconcile this migration'; END IF;
 EXECUTE replace(src,anchor,$patch$'walletShortCents',CASE WHEN l.status='returned' THEN (SELECT a.details->>'shortCents' FROM public.audit_logs a JOIN public.listing_versions v ON v.id::text=a.details->>'listingVersionId' WHERE a.action='listing.returned_wallet_short' AND a.entity_type='listing' AND a.entity_id=l.id AND v.revision=l.current_revision ORDER BY a.created_at DESC LIMIT 1) END,$patch$||anchor);
END $compose$;
COMMIT;
