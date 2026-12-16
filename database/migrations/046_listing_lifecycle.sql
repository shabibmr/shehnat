BEGIN;
SET LOCAL search_path=public,pg_catalog;
CREATE OR REPLACE FUNCTION trade_guard_listing() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF NEW.status NOT IN ('draft','in_review','returned','rejected','awaiting_terms','approved','withdrawn','live') OR (NEW.status='live')<>(NEW.live_at IS NOT NULL) OR NEW.completed_at IS NOT NULL THEN RAISE EXCEPTION 'live funding adapter not enabled'; END IF;
 IF TG_OP='INSERT' THEN
   IF NEW.status<>'draft' OR NEW.approved_version_id IS NOT NULL THEN RAISE EXCEPTION 'listing must start draft'; END IF;
   RETURN NEW;
 END IF;
 IF OLD.manager_party_id<>NEW.manager_party_id OR OLD.listing_number<>NEW.listing_number OR OLD.created_by<>NEW.created_by THEN RAISE EXCEPTION 'listing identity immutable'; END IF;
 IF NEW.current_revision<>OLD.current_revision AND (OLD.status<>'draft' OR NEW.status<>'draft' OR NEW.current_revision<>OLD.current_revision+1) THEN RAISE EXCEPTION 'invalid revision change'; END IF;
 IF NEW.status<>OLD.status AND NOT ((OLD.status='draft' AND NEW.status IN ('in_review','withdrawn')) OR (OLD.status='in_review' AND NEW.status IN ('approved','returned','rejected','withdrawn')) OR (OLD.status='rejected' AND NEW.status='returned' AND EXISTS(SELECT 1 FROM public.listing_versions v JOIN public.approval_subjects sub ON sub.listing_version_id=v.id JOIN public.approval_requests ar ON ar.subject_id=sub.id WHERE v.listing_id=OLD.id AND v.revision=OLD.current_revision AND ar.status='returned')) OR (OLD.status='approved' AND NEW.status='withdrawn' AND NOT EXISTS(SELECT 1 FROM contributions WHERE listing_id=OLD.id)) OR (OLD.status='approved' AND NEW.status='live') OR (OLD.status IN ('returned','awaiting_terms') AND NEW.status IN ('draft','withdrawn'))) THEN RAISE EXCEPTION 'invalid listing transition'; END IF;
 IF NEW.status IN ('approved','live') THEN
 IF NOT EXISTS(SELECT 1 FROM listing_versions v JOIN approval_subjects s ON s.listing_version_id=v.id JOIN approval_requests r ON r.subject_id=s.id JOIN financial_rule_versions fr ON fr.id=v.financial_rule_version_id WHERE v.id=NEW.approved_version_id AND v.listing_id=NEW.id AND v.revision=NEW.current_revision AND r.status='approved' AND fr.status='approved' AND fr.effective_from<=now() AND (fr.effective_to IS NULL OR fr.effective_to>now())) THEN RAISE EXCEPTION 'approved review and financial rule required'; END IF;
 IF NEW.status='live' THEN
   IF OLD.status='live' AND (NEW.live_at IS DISTINCT FROM OLD.live_at OR NEW.approved_version_id IS DISTINCT FROM OLD.approved_version_id) THEN RAISE EXCEPTION 'live identity immutable'; END IF;
   IF NOT EXISTS(SELECT 1 FROM listing_versions lv JOIN contributions c ON c.listing_version_id=lv.id AND c.listing_id=NEW.id AND c.source='manager' AND c.party_id=NEW.manager_party_id WHERE lv.id=NEW.approved_version_id AND c.amount_cents=ceil(lv.funding_target_cents::numeric*lv.manager_capital_pct/100) AND NOT EXISTS(SELECT 1 FROM contribution_refunds WHERE contribution_id=c.id)) THEN RAISE EXCEPTION 'manager deposit required'; END IF;
 END IF;
 ELSIF NEW.status='withdrawn' AND OLD.status IN ('approved','withdrawn') AND NEW.approved_version_id IS NOT DISTINCT FROM OLD.approved_version_id THEN NULL;
 ELSIF NEW.approved_version_id IS NOT NULL THEN RAISE EXCEPTION 'unexpected approved revision'; END IF;
 IF NEW.status IN ('returned','rejected') AND OLD.status='in_review' AND NOT EXISTS(SELECT 1 FROM listing_versions v JOIN approval_subjects s ON s.listing_version_id=v.id JOIN approval_requests r ON r.subject_id=s.id WHERE v.listing_id=NEW.id AND v.revision=NEW.current_revision AND ((NEW.status='returned' AND r.status='returned') OR (NEW.status='rejected' AND r.status IN ('rejected','cancelled')))) THEN RAISE EXCEPTION 'terminal review required'; END IF;
 IF NEW.status='in_review' AND NOT EXISTS(SELECT 1 FROM listing_versions WHERE listing_id=NEW.id AND revision=NEW.current_revision) THEN RAISE EXCEPTION 'missing listing revision'; END IF;
 IF NEW.status='in_review' AND OLD.status='draft' AND EXISTS(SELECT 1 FROM listing_versions v JOIN approval_subjects s ON s.listing_version_id=v.id JOIN approval_requests r ON r.subject_id=s.id WHERE v.listing_id=NEW.id AND v.revision=NEW.current_revision) THEN RAISE EXCEPTION 'new revision required after review'; END IF;
 RETURN NEW;
END $$;
CREATE OR REPLACE FUNCTION trade_reopen_listing(p_actor uuid,p_listing uuid,p_version integer)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pid uuid; l public.listings%ROWTYPE;
BEGIN
 SELECT p.id INTO pid FROM public.parties p JOIN public.users u ON u.id=p.user_id JOIN public.manager_profiles m ON m.party_id=p.id JOIN public.party_roles pr ON pr.party_id=p.id AND pr.role_code='manager' AND pr.status='active'
 WHERE u.id=p_actor AND u.account_type='customer' AND u.status='active' AND p.status='active' AND p.kyc_status='approved'
 AND EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=u.id AND ur.revoked_at IS NULL AND pm.code='listing.create')
 AND NOT EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('listing_block','account_suspension') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL)
 FOR UPDATE OF p;
 IF NOT FOUND THEN RAISE EXCEPTION 'manager_required' USING ERRCODE='42501'; END IF;

 IF p_version IS NULL OR p_version<1 THEN RAISE EXCEPTION 'invalid_version' USING ERRCODE='22023'; END IF;
 UPDATE public.listings SET status='draft',version=version+1 WHERE id=p_listing AND manager_party_id=pid AND status='returned' AND version=p_version AND NOT EXISTS(SELECT 1 FROM public.listing_versions v JOIN public.listing_terms_offers o ON o.listing_version_id=v.id WHERE v.listing_id=p_listing AND v.revision=listings.current_revision AND o.expires_at>clock_timestamp() AND NOT EXISTS(SELECT 1 FROM public.listing_terms_responses tr WHERE tr.offer_id=o.id)) RETURNING * INTO l;
 IF NOT FOUND THEN RAISE EXCEPTION 'reopen_not_returned' USING ERRCODE='40001'; END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','listing.reopen','listing',l.id,jsonb_build_object('from','returned','to','draft','revision',l.current_revision));
 RETURN jsonb_build_object('id',l.id,'version',l.version,'status',l.status);
END $$;
CREATE FUNCTION public.trade_deposit_deadline(p_listing uuid) RETURNS timestamptz
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT ar.decided_at + make_interval(days=>CASE WHEN ss.value_type='number' AND ss.value::text ~ '^[1-9][0-9]{0,2}$' THEN ss.value::text::integer ELSE NULL END)
 FROM public.listings l JOIN public.approval_subjects sub ON sub.listing_version_id=l.approved_version_id JOIN public.approval_requests ar ON ar.subject_id=sub.id AND ar.status='approved'
 JOIN public.system_settings ss ON ss.key='listing.deposit_timeout_days' WHERE l.id=p_listing;
$$;
REVOKE ALL ON FUNCTION public.trade_deposit_deadline(uuid) FROM PUBLIC;
CREATE OR REPLACE FUNCTION fund_listing(p_listing uuid,p_actor uuid,p_source text,p_amount bigint,p_key text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE l public.listings%ROWTYPE; v public.listing_versions%ROWTYPE; p uuid; w uuid; esc uuid; jid uuid; cid uuid; prior record; key text; raised numeric;
BEGIN
 IF NOT public.internal_funding_enabled() THEN RAISE EXCEPTION 'internal funding disabled'; END IF;
 IF p_source NOT IN ('manager','investor') OR p_amount IS NULL OR p_amount<=0 OR p_key IS NULL OR length(p_key) NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'invalid funding command'; END IF;
 SELECT id INTO p FROM public.parties WHERE user_id=p_actor FOR UPDATE;
 IF p IS NULL THEN RAISE EXCEPTION 'party required'; END IF;
 SELECT * INTO l FROM public.listings WHERE id=p_listing FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'listing missing'; END IF;
 key:='fund:'||p_actor||':'||p_key;
 PERFORM pg_advisory_xact_lock(hashtextextended(key,0));
 SELECT c.id,c.listing_id,c.source,c.party_id,c.amount_cents,c.ledger_transaction_id INTO prior FROM public.contributions c JOIN public.ledger_transactions t ON t.id=c.ledger_transaction_id WHERE t.idempotency_key=key;
 IF FOUND THEN
 IF prior.listing_id<>p_listing OR prior.source<>p_source OR prior.party_id<>p OR prior.amount_cents<>p_amount THEN RAISE EXCEPTION 'funding idempotency conflict'; END IF;
 RETURN jsonb_build_object('contributionId',prior.id,'journalId',prior.ledger_transaction_id,'replayed',true);
 END IF;
 IF p_source='manager' AND (l.status<>'approved' OR coalesce(public.trade_deposit_deadline(l.id)<=clock_timestamp(),true)) THEN RAISE EXCEPTION 'manager_deposit_unavailable'; END IF;
 SELECT * INTO v FROM public.listing_versions WHERE id=l.approved_version_id;
 IF NOT FOUND THEN RAISE EXCEPTION 'listing not approved'; END IF;
 SELECT id INTO w FROM public.ledger_accounts WHERE party_id=p AND kind='wallet';
 SELECT id INTO esc FROM public.ledger_accounts WHERE listing_id=l.id AND kind='escrow';
 IF w IS NULL OR esc IS NULL THEN RAISE EXCEPTION 'funding accounts missing'; END IF;
 -- Journal and contribution validation are atomic; rejection rolls back the journal.
 jid:=public.ledger_post('listing_'||p_source||'_funding',key,jsonb_build_array(jsonb_build_object('account_id',w,'amount_cents',(-p_amount)::text),jsonb_build_object('account_id',esc,'amount_cents',p_amount::text)),l.id::text,NULL,p_actor);
 INSERT INTO public.contributions(listing_id,listing_version_id,source,party_id,source_account_id,amount_cents,ledger_transaction_id,created_by) VALUES(l.id,v.id,p_source,p,w,p_amount,jid,p_actor) RETURNING id INTO cid;
 IF p_source='manager' THEN UPDATE public.listings SET status='live',live_at=now(),version=version+1 WHERE id=l.id; END IF;
 SELECT coalesce(sum(amount_cents),0) INTO raised FROM public.contributions WHERE listing_id=l.id;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','listing.'||p_source||'_funding','contribution',cid);
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,payload) VALUES('listing.funded','listing',l.id,'contribution:'||cid,jsonb_build_object('contributionId',cid,'fullyFunded',raised=v.funding_target_cents));
 RETURN jsonb_build_object('contributionId',cid,'journalId',jid,'replayed',false,'raisedCents',raised::text,'remainingCents',(v.funding_target_cents-raised)::text);
END $$;
CREATE FUNCTION public.trade_withdraw_listing(p_actor uuid,p_listing uuid,p_version integer,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE l public.listings%ROWTYPE; r public.approval_requests%ROWTYPE; pid uuid;
BEGIN
 IF p_version IS NULL OR p_version<1 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid withdrawal' USING ERRCODE='22023'; END IF;
 SELECT p.id INTO pid FROM public.parties p JOIN public.users u ON u.id=p.user_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer' AND p.status='active' FOR UPDATE OF p;
 IF NOT FOUND THEN RAISE EXCEPTION 'customer required' USING ERRCODE='42501'; END IF;
 SELECT ar.* INTO r FROM public.listings x JOIN public.listing_versions v ON v.listing_id=x.id AND v.revision=x.current_revision JOIN public.approval_subjects sub ON sub.listing_version_id=v.id JOIN public.approval_requests ar ON ar.subject_id=sub.id WHERE x.id=p_listing AND x.manager_party_id=pid AND ar.status='pending' FOR UPDATE OF ar NOWAIT;
 SELECT * INTO l FROM public.listings WHERE id=p_listing AND manager_party_id=pid FOR UPDATE NOWAIT;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF l.version<>p_version OR l.status NOT IN ('draft','in_review','returned','awaiting_terms','approved') OR EXISTS(SELECT 1 FROM public.contributions WHERE listing_id=l.id) THEN RAISE EXCEPTION 'withdrawal_unavailable' USING ERRCODE='40001'; END IF;
 IF l.status='in_review' THEN
 IF r.id IS NULL OR NOT EXISTS(SELECT 1 FROM public.approval_subjects sub JOIN public.listing_versions v ON v.id=sub.listing_version_id WHERE sub.id=r.subject_id AND v.listing_id=l.id AND v.revision=l.current_revision) THEN RAISE EXCEPTION 'stale_review' USING ERRCODE='40001'; END IF;
 UPDATE public.approval_requests SET status='cancelled',decided_at=now(),version=version+1 WHERE id=r.id;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','approval.withdrawn','approval_request',r.id,jsonb_build_object('reason',btrim(p_reason)));
 END IF;
 UPDATE public.listings SET status='withdrawn',version=version+1 WHERE id=l.id;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','listing.withdraw','listing',l.id,jsonb_build_object('from',l.status,'reason',btrim(p_reason),'revision',l.current_revision));
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,payload) VALUES('listing.withdrawn','listing',l.id,'listing:'||l.id||':withdrawn',jsonb_build_object('previousStatus',l.status));
 RETURN jsonb_build_object('id',l.id,'status','withdrawn','version',l.version+1);
END $$;
REVOKE ALL ON FUNCTION public.trade_withdraw_listing(uuid,uuid,integer,text) FROM PUBLIC;
CREATE FUNCTION public.trade_own_lifecycle(p_actor uuid,p_listing uuid,p_offset integer)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE l public.listings%ROWTYPE; items jsonb;
BEGIN
 IF p_offset IS NULL OR p_offset NOT BETWEEN 0 AND 100000 THEN RAISE EXCEPTION 'invalid offset' USING ERRCODE='22023'; END IF;
 SELECT x.* INTO l FROM public.listings x JOIN public.parties p ON p.id=x.manager_party_id JOIN public.users u ON u.id=p.user_id WHERE x.id=p_listing AND u.id=p_actor AND u.status='active' AND u.account_type='customer' AND p.status='active';
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.created_at DESC,q.id DESC),'[]'::jsonb) INTO items FROM (SELECT id,previous_status,new_status,created_at FROM public.listing_status_history WHERE listing_id=l.id ORDER BY created_at DESC,id DESC OFFSET p_offset LIMIT 101) q;
 RETURN jsonb_build_object('id',l.id,'status',l.status,'version',l.version,'revision',l.current_revision,'depositDeadline',CASE WHEN l.status='approved' THEN public.trade_deposit_deadline(l.id) ELSE NULL END,'items',CASE WHEN jsonb_array_length(items)>100 THEN items-100 ELSE items END,'hasMore',jsonb_array_length(items)>100);
END $$;
REVOKE ALL ON FUNCTION public.trade_own_lifecycle(uuid,uuid,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.trade_withdraw_listing(uuid,uuid,integer,text),public.trade_own_lifecycle(uuid,uuid,integer) TO shehnat_api_trade;
COMMIT;
