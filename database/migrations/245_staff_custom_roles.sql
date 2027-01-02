BEGIN;
-- ADW-055: the owner can make roles by ticking permissions. Built-in roles keep their
-- role-name checks exactly as before; only custom (non-system) roles pass by permission.
ALTER TABLE public.roles ADD COLUMN version integer NOT NULL DEFAULT 1;

-- Operations work had no permission to tick; it was tied to the role name. Seed 008
-- repeats this for a fresh database, where roles are seeded after the migrations.
INSERT INTO public.permissions(code,name,module) VALUES('shipment.operate','Shipment operations','shipment') ON CONFLICT(code) DO NOTHING;
INSERT INTO public.role_permissions(role_id,permission_id) SELECT r.id,p.id FROM public.roles r CROSS JOIN public.permissions p
 WHERE r.code IN ('owner','operations') AND p.code='shipment.operate' ON CONFLICT(role_id,permission_id) DO NOTHING;

CREATE FUNCTION public.staff_custom_role_grants(p_actor uuid,p_code text) RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL
  JOIN public.roles r ON r.id=ur.role_id AND r.is_active AND NOT r.is_system
  JOIN public.role_permissions rp ON rp.role_id=r.id JOIN public.permissions pm ON pm.id=rp.permission_id
  WHERE u.id=p_actor AND u.account_type='staff' AND u.status='active' AND pm.code=p_code)
$$;

CREATE FUNCTION public.staff_role_list(p_actor uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE items jsonb;
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner required' USING ERRCODE='42501'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.system DESC,lower(q.name),q.id),'[]'::jsonb) INTO items FROM (
  SELECT r.id,r.code,r.name,r.is_system AS system,r.is_active AS active,r.version,
   coalesce((SELECT jsonb_agg(pm.code ORDER BY pm.code) FROM public.role_permissions rp JOIN public.permissions pm ON pm.id=rp.permission_id WHERE rp.role_id=r.id),'[]'::jsonb) AS permissions,
   (SELECT count(*) FROM public.user_roles ur WHERE ur.role_id=r.id AND ur.revoked_at IS NULL) AS holders
  FROM public.roles r WHERE r.code<>'customer') q;
 RETURN jsonb_build_object('items',items);
END $$;

-- Creates a custom role (p_id NULL) or replaces its name, ticks and state.
CREATE FUNCTION public.staff_role_save(p_actor uuid,p_id uuid,p_version integer,p_name text,p_permissions text[],p_active boolean,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE target public.roles%ROWTYPE; label text:=btrim(coalesce(p_name,'')); ticks text[]; old_ticks text[]; decidable uuid[]:='{}';
BEGIN
 PERFORM pg_advisory_xact_lock(41902);
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner required' USING ERRCODE='42501'; END IF;
 SELECT array_agg(DISTINCT t ORDER BY t) INTO ticks FROM unnest(p_permissions) t;
 IF length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 OR length(label) NOT BETWEEN 1 AND 100 OR p_active IS NULL
  OR ticks IS NULL OR cardinality(ticks)<>cardinality(p_permissions)
  OR NOT ticks <@ ARRAY['application.review','application.approve','listing.review','listing.approve','bank.verify','treasury.manage','shipment.operate']
  -- Approving needs the matching review tick, and the listing queue needs application review.
  OR ('application.approve'=ANY(ticks) AND NOT 'application.review'=ANY(ticks))
  OR ('listing.approve'=ANY(ticks) AND NOT 'listing.review'=ANY(ticks))
  OR ('listing.review'=ANY(ticks) AND NOT 'application.review'=ANY(ticks))
 THEN RAISE EXCEPTION 'invalid role' USING ERRCODE='22023'; END IF;
 IF p_id IS NOT NULL THEN
  SELECT * INTO target FROM public.roles WHERE id=p_id FOR UPDATE;
  IF NOT FOUND OR target.is_system THEN RAISE EXCEPTION 'role cannot be edited' USING ERRCODE='42501'; END IF;
  IF p_version IS DISTINCT FROM target.version THEN RAISE EXCEPTION 'stale role version' USING ERRCODE='40001'; END IF;
 ELSIF NOT p_active THEN RAISE EXCEPTION 'invalid role' USING ERRCODE='22023';
 END IF;
 IF EXISTS(SELECT 1 FROM public.roles x WHERE lower(x.name)=lower(label) AND x.id IS DISTINCT FROM p_id) THEN RAISE EXCEPTION 'role_name_taken' USING ERRCODE='23505'; END IF;
 IF p_id IS NULL THEN
  INSERT INTO public.roles(code,name) VALUES('custom_'||replace(uuidv7()::text,'-',''),label) RETURNING * INTO target;
  old_ticks:='{}';
 ELSE
  SELECT coalesce(array_agg(pm.code::text ORDER BY pm.code),'{}') INTO old_ticks FROM public.role_permissions rp JOIN public.permissions pm ON pm.id=rp.permission_id WHERE rp.role_id=p_id;
  IF NOT p_active AND EXISTS(SELECT 1 FROM public.user_roles ur WHERE ur.role_id=p_id AND ur.revoked_at IS NULL) THEN RAISE EXCEPTION 'role_in_use' USING ERRCODE='23514'; END IF;
  -- Do not strand pending reviews. Assignment commands also lock the assignee.
  PERFORM 1 FROM public.users u WHERE u.id IN (SELECT ur.user_id FROM public.user_roles ur WHERE ur.role_id=p_id AND ur.revoked_at IS NULL) ORDER BY u.id FOR UPDATE;
  SELECT coalesce(array_agg(q.id),'{}') INTO decidable FROM public.approval_requests q
   WHERE q.status='pending' AND q.assigned_to IN (SELECT ur.user_id FROM public.user_roles ur WHERE ur.role_id=p_id AND ur.revoked_at IS NULL)
   AND CASE WHEN q.subject_type='treasury_funding' THEN public.treasury_staff(q.assigned_to) AND public.common_can_review(q.assigned_to,q.current_step_id)
    ELSE public.iam_reviewer_eligible(q.assigned_to,q.id) END;
  UPDATE public.roles SET name=label,is_active=p_active,version=version+1 WHERE id=p_id RETURNING * INTO target;
 END IF;
 DELETE FROM public.role_permissions rp USING public.permissions pm WHERE rp.role_id=target.id AND pm.id=rp.permission_id AND NOT pm.code=ANY(ticks);
 INSERT INTO public.role_permissions(role_id,permission_id,assigned_by) SELECT target.id,pm.id,p_actor FROM public.permissions pm WHERE pm.code=ANY(ticks) ON CONFLICT(role_id,permission_id) DO NOTHING;
 IF (SELECT count(*) FROM public.role_permissions rp WHERE rp.role_id=target.id)<>cardinality(ticks) THEN RAISE EXCEPTION 'invalid role' USING ERRCODE='22023'; END IF;
 IF EXISTS(SELECT 1 FROM public.approval_requests q WHERE q.id=ANY(decidable)
   AND NOT CASE WHEN q.subject_type='treasury_funding' THEN public.treasury_staff(q.assigned_to) AND public.common_can_review(q.assigned_to,q.current_step_id)
    ELSE public.iam_reviewer_eligible(q.assigned_to,q.id) END) THEN RAISE EXCEPTION 'pending_assignments' USING ERRCODE='23514'; END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
 VALUES(p_actor,'user',CASE WHEN p_id IS NULL THEN 'staff.role.create' ELSE 'staff.role.update' END,'role',target.id,
  jsonb_build_object('reason',btrim(p_reason),'version',target.version,
   'before',CASE WHEN p_id IS NULL THEN NULL ELSE jsonb_build_object('permissions',old_ticks) END,
   'after',jsonb_build_object('name',label,'permissions',ticks,'active',p_active)));
 RETURN jsonb_build_object('id',target.id,'version',target.version);
END $$;
REVOKE ALL ON FUNCTION public.staff_role_list(uuid),public.staff_role_save(uuid,uuid,integer,text,text[],boolean,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_role_list(uuid),public.staff_role_save(uuid,uuid,integer,text,text[],boolean,text) TO shehnat_api_staff_review;

-- Each function below is its latest definition with only the custom-role branch added
-- (staff_self_identity also returns the role names).
CREATE OR REPLACE FUNCTION public.common_can_review(actor uuid, step uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE
AS $function$
 SELECT EXISTS(SELECT 1 FROM approval_workflow_steps s JOIN approval_workflows w ON w.id=s.workflow_id JOIN users u ON u.id=actor
 JOIN user_roles ur ON ur.user_id=u.id JOIN roles r ON r.id=ur.role_id
 JOIN role_permissions rp ON rp.role_id=r.id
 WHERE s.id=step AND u.status='active' AND u.account_type='staff' AND ur.revoked_at IS NULL AND r.is_active
 AND ((rp.permission_id=s.required_permission_id AND (r.id=s.required_role_id OR (s.allow_owner_override AND r.code='owner'))
   AND (w.subject_type<>'listing_review' OR EXISTS(SELECT 1 FROM role_permissions lp JOIN permissions pm ON pm.id=lp.permission_id WHERE lp.role_id=r.id AND pm.code='listing.approve')))
  -- A custom role decides what its ticks cover: the step's permission, or listing.approve for listings.
  OR (NOT r.is_system AND EXISTS(SELECT 1 FROM role_permissions cp JOIN permissions pm ON pm.id=cp.permission_id WHERE cp.role_id=r.id
   AND CASE WHEN w.subject_type='listing_review' THEN pm.code='listing.approve' ELSE cp.permission_id=s.required_permission_id END))))
$function$;

CREATE OR REPLACE FUNCTION public.treasury_staff(p_actor uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE
 SET search_path TO 'pg_catalog', 'public', 'pg_temp'
AS $function$ SELECT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles r ON r.id=ur.role_id AND r.is_active WHERE u.id=p_actor AND u.account_type='staff' AND u.status='active' AND r.code IN ('finance','owner'))
  OR public.staff_custom_role_grants(p_actor,'treasury.manage') $function$;

CREATE OR REPLACE FUNCTION public.withdrawal_decide(p_actor uuid, p_id uuid, p_version integer, p_action text, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'pg_temp'
AS $function$
DECLARE r public.withdrawals%ROWTYPE; h public.fund_holds%ROWTYPE; pay public.withdrawal_payouts%ROWTYPE; j uuid; is_finance boolean; is_owner boolean;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 is_owner:=public.common_is_owner(p_actor);
 SELECT EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active WHERE ur.user_id=p_actor AND ur.revoked_at IS NULL AND ro.code='finance')
  OR public.staff_custom_role_grants(p_actor,'treasury.manage') INTO is_finance;
 IF p_action IS NULL OR p_action NOT IN ('finance_approve','owner_approve','reject','cancel') OR p_version IS NULL OR p_version<1 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid decision' USING ERRCODE='22023'; END IF;
 SELECT * INTO r FROM public.withdrawals WHERE id=p_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF p_actor=r.requested_by THEN RAISE EXCEPTION 'independent decision required' USING ERRCODE='42501'; END IF;
 IF r.version<>p_version THEN RAISE EXCEPTION 'stale withdrawal' USING ERRCODE='40001'; END IF;
 IF p_action<>'reject' AND p_action<>'cancel' AND NOT EXISTS(SELECT 1 FROM public.party_bank_accounts b JOIN public.parties p ON p.id=b.party_id JOIN public.users u ON u.id=p.user_id WHERE b.id=r.bank_account_id AND b.party_id=r.party_id AND b.version=r.bank_version AND b.is_active AND b.verification_status='verified' AND p.status='active' AND p.kyc_status='approved' AND u.status='active' AND NOT EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('withdrawal_block','wallet_hold','account_suspension') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL) AND NOT EXISTS(SELECT 1 FROM public.country_restrictions x WHERE x.country_id=b.bank_country_id AND x.restriction_type IN ('banking','all') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.revoked_at IS NULL)) THEN RAISE EXCEPTION 'destination or eligibility changed' USING ERRCODE='40001'; END IF;
 IF p_action='finance_approve' AND r.status='pending' THEN
  IF NOT is_finance THEN RAISE EXCEPTION 'finance required' USING ERRCODE='42501'; END IF;
  UPDATE public.withdrawals SET status=CASE WHEN amount_cents>=1000000 THEN 'review' ELSE 'approved' END,finance_approved_by=p_actor,decision_reason=btrim(p_reason),version=version+1 WHERE id=r.id RETURNING * INTO r;
 ELSIF p_action='owner_approve' AND r.status='review' THEN
  IF NOT is_owner OR r.finance_approved_by=p_actor THEN RAISE EXCEPTION 'independent owner required' USING ERRCODE='42501'; END IF;
  UPDATE public.withdrawals SET status='approved',owner_approved_by=p_actor,decision_reason=btrim(p_reason),version=version+1 WHERE id=r.id RETURNING * INTO r;
 ELSIF p_action='reject' AND r.status IN ('pending','review','approved') THEN
  IF NOT is_owner AND (NOT is_finance OR r.status<>'pending') THEN RAISE EXCEPTION 'owner required' USING ERRCODE='42501'; END IF;
  SELECT * INTO h FROM public.fund_holds WHERE id=r.fund_hold_id FOR UPDATE;
  j:=public.ledger_post('withdrawal_release','withdrawal-release:'||r.id,jsonb_build_array(jsonb_build_object('account_id',h.hold_account_id,'amount_cents',(-h.amount_cents)::text),jsonb_build_object('account_id',h.wallet_account_id,'amount_cents',h.amount_cents::text)),r.id::text,btrim(p_reason),p_actor,h.hold_transaction_id);
  UPDATE public.fund_holds SET status='released',resolution_transaction_id=j,resolved_at=now() WHERE id=h.id;
  UPDATE public.withdrawals SET status='rejected',decision_reason=btrim(p_reason),version=version+1 WHERE id=r.id RETURNING * INTO r;
 ELSIF p_action='cancel' AND r.status IN ('approved','processing') THEN
  -- The approver and the claimant cannot release the hold. A recorded transfer cannot be cancelled.
  IF p_actor IS NOT DISTINCT FROM r.finance_approved_by OR p_actor IS NOT DISTINCT FROM r.owner_approved_by THEN RAISE EXCEPTION 'independent_approval_required' USING ERRCODE='42501'; END IF;
  IF r.status='processing' THEN
   SELECT * INTO pay FROM public.withdrawal_payouts WHERE withdrawal_id=r.id FOR UPDATE;
   IF NOT FOUND OR pay.sent_by IS NOT NULL THEN RAISE EXCEPTION 'invalid withdrawal state' USING ERRCODE='40001'; END IF;
   IF p_actor=pay.claimed_by THEN RAISE EXCEPTION 'independent_approval_required' USING ERRCODE='42501'; END IF;
   DELETE FROM public.withdrawal_payouts WHERE withdrawal_id=r.id;
  END IF;
  SELECT * INTO h FROM public.fund_holds WHERE id=r.fund_hold_id FOR UPDATE;
  j:=public.ledger_post('withdrawal_release','withdrawal-release:'||r.id,jsonb_build_array(jsonb_build_object('account_id',h.hold_account_id,'amount_cents',(-h.amount_cents)::text),jsonb_build_object('account_id',h.wallet_account_id,'amount_cents',h.amount_cents::text)),r.id::text,btrim(p_reason),p_actor,h.hold_transaction_id);
  UPDATE public.fund_holds SET status='released',resolution_transaction_id=j,resolved_at=now() WHERE id=h.id;
  UPDATE public.withdrawals SET status='cancelled',decision_reason=btrim(p_reason),version=version+1 WHERE id=r.id RETURNING * INTO r;
 ELSE RAISE EXCEPTION 'invalid withdrawal state' USING ERRCODE='40001'; END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','withdrawal.'||p_action,'withdrawal',r.id,jsonb_build_object('reason',btrim(p_reason),'version',r.version));
 RETURN jsonb_build_object('id',r.id,'status',r.status,'version',r.version);
END $function$;

CREATE OR REPLACE FUNCTION public.staff_record_shareholder_review(p_actor uuid, p_request uuid, p_version integer, p_buyer uuid, p_waiver boolean, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'pg_temp'
AS $function$
DECLARE ar public.approval_requests%ROWTYPE; lv public.listing_versions%ROWTYPE; l public.listings%ROWTYPE; x public.listing_shareholder_reviews%ROWTYPE; owner_actor boolean; finance_actor boolean; previous jsonb;
BEGIN
 owner_actor:=public.common_is_owner(p_actor);
 SELECT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles r ON r.id=ur.role_id AND r.is_active WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND r.code='finance')
  OR public.staff_custom_role_grants(p_actor,'treasury.manage') INTO finance_actor;
 IF NOT(owner_actor OR finance_actor) THEN RAISE EXCEPTION 'owner_or_finance_required' USING ERRCODE='42501'; END IF;
 IF p_version IS NULL OR p_version<1 OR p_waiver IS NULL OR (p_waiver AND p_buyer IS NULL) OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid_shareholder_review' USING ERRCODE='22023'; END IF;
 SELECT * INTO ar FROM public.approval_requests WHERE id=p_request AND subject_type='listing_review' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF ar.status<>'pending' OR ar.version<>p_version THEN RAISE EXCEPTION 'stale_version' USING ERRCODE='40001'; END IF;
 SELECT v.* INTO STRICT lv FROM public.approval_subjects sub JOIN public.listing_versions v ON v.id=sub.listing_version_id WHERE sub.id=ar.subject_id;
 SELECT * INTO STRICT l FROM public.listings WHERE id=lv.listing_id FOR UPDATE;
 IF l.status<>'in_review' OR l.current_revision<>lv.revision THEN RAISE EXCEPTION 'stale_review' USING ERRCODE='40001'; END IF;
 SELECT * INTO x FROM public.listing_shareholder_reviews WHERE listing_version_id=lv.id FOR UPDATE;
 previous:=to_jsonb(x);
 IF NOT owner_actor AND (x.listing_version_id IS NULL OR x.buyer_party_id IS DISTINCT FROM p_buyer) THEN RAISE EXCEPTION 'owner_buyer_selection_required' USING ERRCODE='42501'; END IF;
 IF p_buyer IS NOT NULL THEN
 PERFORM 1 FROM public.parties WHERE id=p_buyer FOR UPDATE;
 IF NOT public.shareholder_eligible(p_buyer) OR NOT EXISTS(SELECT 1 FROM public.party_roles WHERE party_id=p_buyer AND role_code='shareholder' AND status='active') THEN RAISE EXCEPTION 'buyer_not_eligible' USING ERRCODE='23514'; END IF;
 END IF;
 INSERT INTO public.listing_shareholder_reviews(listing_version_id,buyer_party_id,buyer_recorded_by,buyer_reason,waiver_requested,waiver_authorized_by,waiver_reason)
 VALUES(lv.id,p_buyer,p_actor,btrim(p_reason),p_waiver,CASE WHEN p_waiver THEN p_actor END,CASE WHEN p_waiver THEN btrim(p_reason) END)
 ON CONFLICT(listing_version_id) DO UPDATE SET buyer_party_id=EXCLUDED.buyer_party_id,buyer_recorded_by=CASE WHEN listing_shareholder_reviews.buyer_party_id IS DISTINCT FROM EXCLUDED.buyer_party_id THEN EXCLUDED.buyer_recorded_by ELSE listing_shareholder_reviews.buyer_recorded_by END,buyer_reason=CASE WHEN listing_shareholder_reviews.buyer_party_id IS DISTINCT FROM EXCLUDED.buyer_party_id THEN EXCLUDED.buyer_reason ELSE listing_shareholder_reviews.buyer_reason END,waiver_requested=EXCLUDED.waiver_requested,waiver_authorized_by=EXCLUDED.waiver_authorized_by,waiver_reason=EXCLUDED.waiver_reason,version=listing_shareholder_reviews.version+1,updated_at=now()
 RETURNING * INTO x;
 UPDATE public.approval_requests SET version=version+1 WHERE id=ar.id RETURNING version INTO ar.version;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','listing.shareholder_review','listing',l.id,jsonb_build_object('before',previous,'after',to_jsonb(x),'reason',btrim(p_reason),'approvalRequestId',ar.id,'financialExecutionEnabled',false));
 RETURN jsonb_build_object('buyerPartyId',x.buyer_party_id,'waiverRequested',x.waiver_requested,'version',ar.version,'financialExecutionEnabled',false);
END $function$;

CREATE OR REPLACE FUNCTION public.staff_shareholder_review(p_actor uuid, p_request uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'pg_temp'
AS $function$
DECLARE ar public.approval_requests%ROWTYPE; lv public.listing_versions%ROWTYPE; l public.listings%ROWTYPE; x public.listing_shareholder_reviews%ROWTYPE; items jsonb; owner_actor boolean; finance_actor boolean; rule_params jsonb; amount numeric; bps integer; rules_ready boolean:=false;
BEGIN
 owner_actor:=public.common_is_owner(p_actor);
 SELECT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles r ON r.id=ur.role_id AND r.is_active WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND r.code='finance')
  OR public.staff_custom_role_grants(p_actor,'treasury.manage') INTO finance_actor;
 IF NOT(owner_actor OR finance_actor) THEN PERFORM public.trade_read_review(p_actor,p_request); END IF;
 SELECT * INTO ar FROM public.approval_requests WHERE id=p_request AND subject_type='listing_review' FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT v.* INTO STRICT lv FROM public.approval_subjects sub JOIN public.listing_versions v ON v.id=sub.listing_version_id WHERE sub.id=ar.subject_id;
 SELECT * INTO STRICT l FROM public.listings WHERE id=lv.listing_id FOR SHARE;
 IF ar.status<>'pending' OR l.status<>'in_review' OR l.current_revision<>lv.revision THEN RAISE EXCEPTION 'stale_review' USING ERRCODE='40001'; END IF;
 SELECT * INTO x FROM public.listing_shareholder_reviews WHERE listing_version_id=lv.id;
 SELECT parameters INTO rule_params FROM public.financial_rule_versions WHERE id=lv.financial_rule_version_id AND status='approved' AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now());
 IF jsonb_typeof(rule_params->'shareholderShareBps')='number' AND coalesce(rule_params->>'shareholderShareBps','') ~ '^(0|[1-9][0-9]{0,4})$' THEN
   rules_ready:=(rule_params->>'shareholderShareBps')::integer<=10000;
 END IF;
 IF coalesce(x.waiver_requested,false) THEN
   IF jsonb_typeof(rule_params->'waiverStandInBps')='number' AND coalesce(rule_params->>'waiverStandInBps','') ~ '^[1-9][0-9]{0,4}$' THEN
     bps:=(rule_params->>'waiverStandInBps')::integer; amount:=lv.funding_target_cents::numeric*bps/10000;
     rules_ready:=rules_ready AND bps<=10000 AND amount=trunc(amount) AND amount>0;
     IF bps>10000 OR amount<>trunc(amount) OR amount<=0 THEN bps:=NULL;amount:=NULL; END IF;
   ELSE rules_ready:=false; END IF;
 END IF;
 items:='[]'::jsonb;
 IF owner_actor THEN
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.display_name,q.id),'[]'::jsonb) INTO items FROM
 (SELECT p.id,p.display_name FROM public.parties p JOIN public.party_roles r ON r.party_id=p.id AND r.role_code='shareholder' AND r.status='active' WHERE public.shareholder_eligible(p.id) ORDER BY p.display_name,p.id LIMIT 101) q;
 END IF;
 RETURN jsonb_build_object('managerShareholder',EXISTS(SELECT 1 FROM public.party_roles mr WHERE mr.party_id=l.manager_party_id AND mr.role_code='shareholder' AND mr.status='active'),'shareholderListing',(x.buyer_party_id IS NOT NULL OR EXISTS(SELECT 1 FROM public.party_roles mr WHERE mr.party_id=l.manager_party_id AND mr.role_code='shareholder' AND mr.status='active')),'buyerPartyId',x.buyer_party_id,'buyerName',(SELECT display_name FROM public.parties WHERE id=x.buyer_party_id),'buyerEligible',coalesce(public.shareholder_eligible(x.buyer_party_id) AND EXISTS(SELECT 1 FROM public.party_roles WHERE party_id=x.buyer_party_id AND role_code='shareholder' AND status='active'),false),'waiverRequested',coalesce(x.waiver_requested,false),'version',ar.version,'canSelectBuyer',owner_actor,'canAuthorizeWaiver',owner_actor OR finance_actor,'candidates',CASE WHEN jsonb_array_length(items)>100 THEN items-100 ELSE items END,'hasMore',jsonb_array_length(items)>100,'financialExecutionEnabled',public.shareholder_funding_enabled() AND (NOT coalesce(x.waiver_requested,false) OR (public.internal_funding_enabled() AND public.treasury_funding_enabled())),'financialRulesReady',rules_ready,'standInBps',bps,'standInCents',amount::bigint::text,'independentApprover',x.waiver_authorized_by IS DISTINCT FROM p_actor);
END $function$;

CREATE OR REPLACE FUNCTION public.overrun_staff_capabilities(p_actor uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'pg_temp'
AS $function$
 SELECT jsonb_build_object('operations',EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles r ON r.id=ur.role_id AND r.is_active WHERE u.id=p_actor AND u.account_type='staff' AND u.status='active' AND r.code IN ('operations','owner'))
  OR public.staff_custom_role_grants(p_actor,'shipment.operate'),'finance',public.treasury_staff(p_actor) AND EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id AND r.is_active JOIN public.role_permissions rp ON rp.role_id=r.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=p_actor AND ur.revoked_at IS NULL AND pm.code='treasury.manage'))
$function$;

CREATE OR REPLACE FUNCTION public.shipment_actor(p_actor uuid, p_manager uuid)
 RETURNS text
 LANGUAGE plpgsql
 STABLE
 SET search_path TO 'pg_catalog', 'public', 'pg_temp'
AS $function$
BEGIN
 IF EXISTS(SELECT 1 FROM public.users u JOIN public.parties p ON p.user_id=u.id JOIN public.party_roles r ON r.party_id=p.id WHERE u.id=p_actor AND u.account_type='customer' AND u.status='active' AND p.id=p_manager AND p.status='active' AND p.kyc_status='approved' AND r.role_code='manager' AND r.status='active' AND NOT EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('account_suspension','listing_block') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL)) THEN RETURN 'manager'; END IF;
 IF EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id JOIN public.roles ro ON ro.id=ur.role_id WHERE u.id=p_actor AND u.account_type='staff' AND u.status='active' AND ur.revoked_at IS NULL AND ro.is_active AND ro.code IN ('operations','owner'))
  OR public.staff_custom_role_grants(p_actor,'shipment.operate') THEN RETURN 'operations'; END IF;
 RAISE EXCEPTION 'shipment forbidden' USING ERRCODE='42501';
END $function$;

CREATE OR REPLACE FUNCTION public.amendment_assignee_valid(p_shipment uuid, p_kind text, p_actor uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE
 SET search_path TO 'pg_catalog', 'public', 'pg_temp'
AS $function$
 SELECT p_actor IS NULL OR (CASE WHEN p_kind='operations' THEN EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id JOIN public.roles r ON r.id=ur.role_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND ur.revoked_at IS NULL AND r.is_active AND r.code IN ('operations','owner'))
  OR public.staff_custom_role_grants(p_actor,'shipment.operate') WHEN p_kind='manager' THEN EXISTS(SELECT 1 FROM public.shipments sh JOIN public.listings l ON l.approved_version_id=sh.listing_version_id JOIN public.parties p ON p.id=l.manager_party_id JOIN public.users u ON u.id=p.user_id JOIN public.party_roles pr ON pr.party_id=p.id AND pr.role_code='manager' AND pr.status='active' WHERE sh.id=p_shipment AND u.id=p_actor AND u.status='active' AND u.account_type='customer' AND p.status='active' AND p.kyc_status='approved' AND NOT EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('listing_block','account_suspension') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL)) ELSE false END)
$function$;

CREATE OR REPLACE FUNCTION public.amendment_reviewer(p_actor uuid, p_shipment uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE
 SET search_path TO 'pg_catalog', 'public', 'pg_temp'
AS $function$
 SELECT EXISTS(SELECT 1 FROM public.shipments sh JOIN public.listings l ON l.approved_version_id=sh.listing_version_id JOIN public.users u ON u.id=p_actor AND u.status='active' AND u.account_type='staff' JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles r ON r.id=ur.role_id AND r.is_active JOIN public.role_permissions rp ON rp.role_id=r.id JOIN public.permissions p ON p.id=rp.permission_id AND p.code='listing.approve' WHERE sh.id=p_shipment AND (r.code='owner' OR ((r.code='reviewer' OR NOT r.is_system) AND EXISTS(SELECT 1 FROM public.approval_requests ar JOIN public.approval_subjects a ON a.id=ar.subject_id WHERE a.listing_version_id=sh.listing_version_id AND ar.status='approved' AND ar.assigned_to=p_actor))))
$function$;

CREATE OR REPLACE FUNCTION public.iam_change_staff_role(p_actor uuid, p_target uuid, p_version integer, p_role text, p_grant boolean, p_reason text)
 RETURNS integer
 LANGUAGE plpgsql
 SET search_path TO 'pg_catalog', 'public', 'pg_temp'
AS $function$
DECLARE rid uuid; v integer; affected integer;
BEGIN
 PERFORM pg_advisory_xact_lock(41902);
 IF NOT public.common_is_owner(p_actor) OR p_actor=p_target THEN RAISE EXCEPTION 'owner required' USING ERRCODE='42501'; END IF;
 IF p_role IS NULL OR NOT (p_role IN ('reviewer','operations','finance') OR EXISTS(SELECT 1 FROM public.roles x WHERE x.code=p_role AND x.is_active AND NOT x.is_system)) OR p_grant IS NULL OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid role command' USING ERRCODE='22023'; END IF;
 PERFORM 1 FROM public.users WHERE id=p_target AND account_type='staff' AND status='active' AND version=p_version FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'stale staff version' USING ERRCODE='40001'; END IF;
 IF EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id WHERE ur.user_id=p_target AND ur.revoked_at IS NULL AND r.code='owner') THEN RAISE EXCEPTION 'owner target forbidden' USING ERRCODE='42501'; END IF;
 SELECT id INTO STRICT rid FROM public.roles WHERE code=p_role AND is_active;
 IF p_grant THEN
 INSERT INTO public.user_roles(user_id,role_id,assigned_by) VALUES(p_target,rid,p_actor) ON CONFLICT DO NOTHING;
 ELSE
 -- Prevent leaving an active staff account without an active role.
 IF NOT EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id AND r.is_active WHERE ur.user_id=p_target AND ur.revoked_at IS NULL AND ur.role_id<>rid) THEN RAISE EXCEPTION 'last role cannot be revoked' USING ERRCODE='42501'; END IF;
 UPDATE public.user_roles SET revoked_at=now(),revoked_by=p_actor WHERE user_id=p_target AND role_id=rid AND revoked_at IS NULL;
 END IF;
 GET DIAGNOSTICS affected=ROW_COUNT;
 IF affected<>1 THEN RAISE EXCEPTION 'role already in requested state' USING ERRCODE='40001'; END IF;
 UPDATE public.users SET version=version+1,token_version=token_version+1,updated_at=now() WHERE id=p_target RETURNING version INTO v;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
 VALUES(p_actor,'user',CASE WHEN p_grant THEN 'staff.role.grant' ELSE 'staff.role.revoke' END,'user',p_target,jsonb_build_object('role',p_role,'reason',btrim(p_reason),'version',v));
 RETURN v;
END $function$;

CREATE OR REPLACE FUNCTION public.staff_create(p_actor uuid, p_issuer text, p_subject text, p_username text, p_name text, p_role text, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'pg_temp'
AS $function$
DECLARE result jsonb;
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner required' USING ERRCODE='42501'; END IF;
 -- The operator command below also accepts owner. Admin never creates an owner.
 IF p_role IS NULL OR NOT (p_role IN ('reviewer','operations','finance') OR EXISTS(SELECT 1 FROM public.roles x WHERE x.code=p_role AND x.is_active AND NOT x.is_system)) OR p_username IS NULL OR length(p_username) NOT BETWEEN 3 AND 30
  OR p_username !~ '^[a-z][a-z0-9]*([._-][a-z0-9]+)*$' THEN RAISE EXCEPTION 'invalid staff creation' USING ERRCODE='22023'; END IF;
 result:=public.iam_provision_named_staff(p_actor,p_issuer,p_subject,p_username||'@staff.shehnat.invalid',p_role,p_name,p_reason);
 UPDATE public.users SET staff_username=p_username WHERE id=(result->>'id')::uuid;
 RETURN result;
END $function$;

CREATE OR REPLACE FUNCTION public.iam_provision_staff(p_actor uuid, p_issuer text, p_subject text, p_email text, p_role text, p_reason text)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO 'pg_catalog', 'public', 'pg_temp'
AS $function$
DECLARE uid uuid; rid uuid;
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner required' USING ERRCODE='42501'; END IF;
 IF p_issuer IS NULL OR p_issuer !~ '^https://securetoken[.]google[.]com/[a-z0-9-]+$' OR p_subject IS NULL OR length(p_subject) NOT BETWEEN 1 AND 128 OR p_email IS NULL OR length(btrim(p_email)) NOT BETWEEN 3 AND 254 OR position('@' IN p_email)=0 OR p_role IS NULL OR NOT (p_role IN ('owner','reviewer','operations','finance') OR EXISTS(SELECT 1 FROM public.roles x WHERE x.code=p_role AND x.is_active AND NOT x.is_system)) OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid staff provisioning' USING ERRCODE='22023'; END IF;
 SELECT id INTO STRICT rid FROM public.roles WHERE code=p_role AND is_active;
 INSERT INTO public.users(email,password_hash,account_type,status,oidc_issuer,oidc_subject) VALUES(lower(btrim(p_email)),'!external-oidc-disabled','staff','active',p_issuer,p_subject) RETURNING id INTO uid;
 INSERT INTO public.user_roles(user_id,role_id,assigned_by) VALUES(uid,rid,p_actor);
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','staff.provision','user',uid,jsonb_build_object('role',p_role,'reason',btrim(p_reason)));
 RETURN uid;
END $function$;

CREATE OR REPLACE FUNCTION public.staff_self_identity(p_actor uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'pg_temp'
AS $function$
DECLARE result jsonb;
BEGIN
 SELECT jsonb_build_object('id',u.id,'email',u.email,'username',u.staff_username,'displayName',u.staff_display_name,
 'roles',coalesce((SELECT jsonb_agg(r.code ORDER BY r.code) FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id AND r.is_active WHERE ur.user_id=u.id AND ur.revoked_at IS NULL),'[]'::jsonb),
 'roleNames',coalesce((SELECT jsonb_agg(r.name ORDER BY r.code) FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id AND r.is_active WHERE ur.user_id=u.id AND ur.revoked_at IS NULL),'[]'::jsonb))
 INTO result FROM public.users u WHERE u.id=p_actor AND u.account_type='staff' AND u.status='active';
 IF NOT FOUND THEN RAISE EXCEPTION 'staff required' USING ERRCODE='42501'; END IF;
 RETURN result;
END $function$;
COMMIT;
