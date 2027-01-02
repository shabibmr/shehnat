BEGIN;
SET LOCAL search_path=public,pg_catalog;

-- ADR 0026: Wallet-backed Broker contribution replaces per-broker Exposure limit.
-- Keep manager_profiles.exposure_limit column intact for historical/admin compatibility,
-- but remove it as a blocking gate for listing submission, eligibility, and approval.
-- Money switches (finance.internal_funding_enabled) remain FALSE by default.

CREATE OR REPLACE FUNCTION public.broker_wallet_available_cents(p_party uuid)
RETURNS bigint LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
  SELECT greatest(
    coalesce((
      SELECT lb.balance_cents::bigint
      FROM public.ledger_accounts la
      JOIN public.ledger_balances lb ON lb.account_id = la.id
      WHERE la.party_id = p_party AND la.kind = 'wallet'
      LIMIT 1
    ), 0::bigint)
    - coalesce((
      SELECT sum(w.amount_cents)::bigint
      FROM public.withdrawals w
      WHERE w.party_id = p_party AND w.status IN ('pending','approved','processing')
    ), 0::bigint),
    0::bigint
  )
$$;
REVOKE ALL ON FUNCTION public.broker_wallet_available_cents(uuid) FROM PUBLIC;

CREATE OR REPLACE FUNCTION public.broker_required_contribution_cents(p_listing_version uuid)
RETURNS bigint LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
  SELECT ceil(v.funding_target_cents::numeric * v.manager_capital_pct / 100)::bigint
  FROM public.listing_versions v
  WHERE v.id = p_listing_version
$$;
REVOKE ALL ON FUNCTION public.broker_required_contribution_cents(uuid) FROM PUBLIC;

-- Read-only eligibility projection for GET /api/v1/me/manager-profile (DBR-017/018 + ADR 0026).
CREATE OR REPLACE FUNCTION public.broker_submission_eligibility(p_actor uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE
  p public.parties%ROWTYPE;
  u public.users%ROWTYPE;
  r_status text;
  has_profile boolean := false;
  has_perm boolean := false;
  restrictions text[] := ARRAY[]::text[];
  reasons text[] := ARRAY[]::text[];
  wallet_avail bigint := 0;
  is_equity boolean := false;
BEGIN
  SELECT usr.* INTO u FROM public.users usr WHERE usr.id = p_actor AND usr.account_type = 'customer';
  IF NOT FOUND THEN RAISE EXCEPTION 'customer_required' USING ERRCODE='42501'; END IF;
  SELECT pt.* INTO p FROM public.parties pt WHERE pt.user_id = u.id;
  IF NOT FOUND THEN RAISE EXCEPTION 'customer_required' USING ERRCODE='42501'; END IF;

  SELECT pr.status INTO r_status FROM public.party_roles pr WHERE pr.party_id = p.id AND pr.role_code = 'manager';
  SELECT EXISTS(SELECT 1 FROM public.manager_profiles mp WHERE mp.party_id = p.id) INTO has_profile;
  SELECT EXISTS(
    SELECT 1 FROM public.user_roles ur
    JOIN public.roles ro ON ro.id = ur.role_id AND ro.is_active
    JOIN public.role_permissions rp ON rp.role_id = ro.id
    JOIN public.permissions pm ON pm.id = rp.permission_id
    WHERE ur.user_id = u.id AND ur.revoked_at IS NULL AND pm.code = 'listing.create'
  ) INTO has_perm;

  SELECT coalesce(array_agg(DISTINCT x.restriction_type ORDER BY x.restriction_type), ARRAY[]::text[])
    INTO restrictions
  FROM public.party_restrictions x
  WHERE x.party_id = p.id
    AND x.restriction_type IN ('listing_block','account_suspension','wallet_hold')
    AND x.effective_from <= now()
    AND (x.effective_to IS NULL OR x.effective_to > now())
    AND x.released_at IS NULL;

  IF u.status <> 'active' OR p.status <> 'active' THEN
    reasons := array_append(reasons, 'account_inactive');
  END IF;
  IF p.kyc_status <> 'approved' THEN
    reasons := array_append(reasons, 'kyc_not_approved');
  END IF;
  IF r_status IS DISTINCT FROM 'active' OR NOT has_profile OR NOT has_perm THEN
    reasons := array_append(reasons, 'manager_role_not_active');
  END IF;
  IF 'account_suspension' = ANY(restrictions) THEN
    reasons := array_append(reasons, 'account_suspended');
  END IF;
  IF 'listing_block' = ANY(restrictions) THEN
    reasons := array_append(reasons, 'listing_blocked');
  END IF;
  IF 'wallet_hold' = ANY(restrictions) THEN
    reasons := array_append(reasons, 'wallet_on_hold');
  END IF;

  wallet_avail := public.broker_wallet_available_cents(p.id);
  is_equity := coalesce(public.investor_equity_eligible(p_actor), false);

  RETURN jsonb_build_object(
    'canSubmitListing', cardinality(reasons) = 0,
    'blockingReasons', to_jsonb(reasons),
    'restrictionTypes', to_jsonb(restrictions),
    'walletAvailableCents', wallet_avail::text,
    'fundingModel', 'wallet_backed_contribution',
    'isEquityShareholder', is_equity
  );
END $$;
REVOKE ALL ON FUNCTION public.broker_submission_eligibility(uuid) FROM PUBLIC;

-- ADR 0026: Replace exposure_limit check with check-only Wallet balance check at submission.
-- Funds are NOT held/frozen during review.
-- Eligible Equity Shareholders may bypass $0 Wallet check only when a waiver request is attached.
CREATE OR REPLACE FUNCTION public.trade_submit_draft(p_actor uuid,p_listing uuid,p_expected_version integer)
RETURNS integer LANGUAGE plpgsql SET search_path=pg_catalog,public AS $$
DECLARE
  l public.listings%ROWTYPE;
  p public.parties%ROWTYPE;
  v public.listing_versions%ROWTYPE;
  due bigint;
  wallet_avail bigint;
  waiver_bypass boolean := false;
BEGIN
  SELECT * INTO l FROM public.listings WHERE id=p_listing;
  IF NOT FOUND THEN RAISE EXCEPTION 'listing not found'; END IF;
  SELECT * INTO p FROM public.parties WHERE id=l.manager_party_id FOR UPDATE;
  SELECT * INTO l FROM public.listings WHERE id=p_listing FOR UPDATE;
  IF l.status<>'draft' OR l.version<>p_expected_version THEN RAISE EXCEPTION 'stale draft'; END IF;
  IF p.user_id IS DISTINCT FROM p_actor OR p.status<>'active' OR p.kyc_status<>'approved'
    OR NOT EXISTS(SELECT 1 FROM public.users WHERE id=p_actor AND status='active')
    OR NOT EXISTS(SELECT 1 FROM public.party_roles WHERE party_id=p.id AND role_code='manager' AND status='active') THEN
    RAISE EXCEPTION 'manager not eligible';
  END IF;
  IF EXISTS(
    SELECT 1 FROM public.party_restrictions
    WHERE party_id=p.id AND restriction_type IN ('listing_block','account_suspension')
      AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now()) AND released_at IS NULL
  ) THEN
    RAISE EXCEPTION 'manager restricted';
  END IF;

  SELECT * INTO v FROM public.listing_versions WHERE listing_id=l.id AND revision=l.current_revision;
  IF NOT FOUND THEN RAISE EXCEPTION 'missing listing version'; END IF;

  due := ceil(v.funding_target_cents::numeric * v.manager_capital_pct / 100)::bigint;
  wallet_avail := public.broker_wallet_available_cents(p.id);
  waiver_bypass := coalesce(public.investor_equity_eligible(p_actor), false)
    AND EXISTS(SELECT 1 FROM public.listing_deposit_waivers WHERE listing_version_id=v.id);

  IF NOT waiver_bypass AND wallet_avail < due THEN
    RAISE EXCEPTION 'insufficient_wallet_balance' USING ERRCODE='23514';
  END IF;

  IF EXISTS(
    SELECT 1 FROM public.country_restrictions c
    WHERE (
      (c.country_id=v.origin_country_id AND c.restriction_type IN ('shipment_origin','all'))
      OR (c.country_id=v.destination_country_id AND c.restriction_type IN ('shipment_destination','all'))
    )
    AND c.effective_from<=now() AND (c.effective_to IS NULL OR c.effective_to>now()) AND c.revoked_at IS NULL
  ) THEN
    RAISE EXCEPTION 'restricted shipment country';
  END IF;

  UPDATE public.listings SET status='in_review',version=version+1 WHERE id=l.id RETURNING version INTO p_expected_version;
  INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
  VALUES(p_actor,'user','listing.submit','listing',l.id,
    jsonb_build_object('requiredContributionCents',due::text,'walletAvailableCents',wallet_avail::text,'waiverBypass',waiver_bypass));
  INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,payload)
  VALUES('listing.submitted','listing',l.id,'listing:'||l.id||':submitted:'||l.current_revision,
    jsonb_build_object('revision',l.current_revision,'requiredContributionCents',due::text));
  RETURN p_expected_version;
END $$;
REVOKE ALL ON FUNCTION public.trade_submit_draft(uuid,uuid,integer) FROM PUBLIC;

-- ADR 0026: Remove exposure_limit requirement from final approval revalidation.
CREATE OR REPLACE FUNCTION public.trade_revalidate_final_approval() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public AS $$
DECLARE v public.listing_versions%ROWTYPE;
BEGIN
  IF NEW.status<>'approved' OR OLD.status='approved' THEN RETURN NEW; END IF;
  SELECT * INTO STRICT v FROM public.listing_versions WHERE id=NEW.approved_version_id AND listing_id=NEW.id AND revision=NEW.current_revision;
  PERFORM 1 FROM public.parties WHERE id=NEW.manager_party_id FOR UPDATE NOWAIT;
  PERFORM 1 FROM public.manager_profiles WHERE party_id=NEW.manager_party_id FOR UPDATE NOWAIT;
  PERFORM 1 FROM public.users u JOIN public.parties p ON p.user_id=u.id WHERE p.id=NEW.manager_party_id FOR SHARE OF u NOWAIT;
  PERFORM 1 FROM public.party_roles WHERE party_id=NEW.manager_party_id AND role_code='manager' FOR SHARE NOWAIT;
  PERFORM 1 FROM public.countries WHERE id IN (v.origin_country_id,v.destination_country_id) ORDER BY id FOR SHARE NOWAIT;
  PERFORM 1 FROM public.financial_rule_versions WHERE id=v.financial_rule_version_id FOR SHARE NOWAIT;
  IF NOT EXISTS(
    SELECT 1 FROM public.parties p JOIN public.users u ON u.id=p.user_id
    JOIN public.party_roles r ON r.party_id=p.id AND r.role_code='manager' AND r.status='active'
    WHERE p.id=NEW.manager_party_id AND p.status='active' AND p.kyc_status='approved' AND u.status='active'
  ) THEN RAISE EXCEPTION 'manager no longer eligible'; END IF;
  IF EXISTS(
    SELECT 1 FROM public.party_restrictions
    WHERE party_id=NEW.manager_party_id AND restriction_type IN ('listing_block','account_suspension')
      AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now()) AND released_at IS NULL
  ) THEN RAISE EXCEPTION 'manager restricted'; END IF;
  IF (SELECT count(*) FROM public.countries WHERE id IN (v.origin_country_id,v.destination_country_id) AND is_active)<>2 THEN
    RAISE EXCEPTION 'inactive shipment country';
  END IF;
  IF EXISTS(
    SELECT 1 FROM public.country_restrictions c
    WHERE ((c.country_id=v.origin_country_id AND c.restriction_type IN ('shipment_origin','all'))
      OR (c.country_id=v.destination_country_id AND c.restriction_type IN ('shipment_destination','all')))
      AND c.effective_from<=now() AND (c.effective_to IS NULL OR c.effective_to>now()) AND c.revoked_at IS NULL
  ) THEN RAISE EXCEPTION 'restricted shipment country'; END IF;
  IF NOT EXISTS(
    SELECT 1 FROM public.financial_rule_versions
    WHERE id=v.financial_rule_version_id AND status='approved' AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now())
  ) THEN RAISE EXCEPTION 'approved effective financial rules required'; END IF;
  IF (SELECT outcome FROM public.listing_market_assessments WHERE listing_version_id=v.id ORDER BY created_at DESC,id DESC LIMIT 1) IS DISTINCT FROM 'acceptable' THEN
    RAISE EXCEPTION 'acceptable market assessment required';
  END IF;
  RETURN NEW;
END $$;

-- ADR 0026: Update common_apply_approval_action() to:
-- 1) Remove mp.exposure_limit IS NOT NULL gate.
-- 2) When internal_funding_enabled() is TRUE and no shareholder deposit waiver applies:
--    - If available wallet >= required contribution, atomically transfer Wallet -> Escrow and move to 'live'.
--    - If wallet is short, auto-return the listing to the Deal Broker with reason 'insufficient_wallet_balance'.
-- When internal_funding_enabled() is FALSE (default safety gate), preserve the existing approved state without moving funds.
CREATE OR REPLACE FUNCTION public.common_apply_approval_action() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
  r approval_requests%ROWTYPE;
  s approval_workflow_steps%ROWTYPE;
  v application_versions%ROWTYPE;
  a applications%ROWTYPE;
  next_step uuid;
  votes integer;
  owner_actor boolean;
  lv listing_versions%ROWTYPE;
  l listings%ROWTYPE;
  maker uuid;
  fr funding_requests%ROWTYPE;
  has_waiver boolean := false;
  due bigint;
  wallet_avail bigint;
  w_acct uuid;
  esc_acct uuid;
  jid uuid;
  cid uuid;
BEGIN
 SELECT * INTO r FROM approval_requests WHERE id=NEW.request_id FOR UPDATE;
 IF r.status IS DISTINCT FROM 'pending' OR r.current_step_id IS DISTINCT FROM NEW.step_id OR r.workflow_id IS DISTINCT FROM NEW.workflow_id THEN RAISE EXCEPTION 'stale approval action'; END IF;
 SELECT * INTO s FROM approval_workflow_steps WHERE id=r.current_step_id;
 IF r.subject_type='treasury_funding' THEN
   SELECT f.* INTO fr FROM approval_subjects sub JOIN funding_requests f ON f.id=sub.funding_request_id WHERE sub.id=r.subject_id FOR UPDATE OF f;
   IF fr.status IS DISTINCT FROM 'proposed' OR fr.approval_request_id IS DISTINCT FROM r.id THEN RAISE EXCEPTION 'stale treasury proposal'; END IF;
   maker:=fr.requested_by;
 ELSIF r.subject_type='listing_review' THEN
   SELECT listing_ver.* INTO lv FROM approval_subjects sub JOIN listing_versions listing_ver ON listing_ver.id=sub.listing_version_id WHERE sub.id=r.subject_id;
   SELECT * INTO l FROM listings WHERE id=lv.listing_id FOR UPDATE;
   IF l.current_revision IS DISTINCT FROM lv.revision OR l.status IS DISTINCT FROM 'in_review' THEN RAISE EXCEPTION 'stale listing revision'; END IF;
   maker:=lv.created_by;
 ELSE
   SELECT av.* INTO v FROM approval_subjects sub JOIN application_versions av ON av.id=sub.application_version_id WHERE sub.id=r.subject_id;
   SELECT * INTO a FROM applications WHERE id=v.application_id FOR UPDATE;
   IF a.current_revision<>v.revision OR a.status NOT IN ('submitted','under_review') THEN RAISE EXCEPTION 'stale application revision'; END IF;
   maker:=v.submitted_by;
 END IF;
 owner_actor:=common_is_owner(NEW.actor_id);
 IF NOT common_can_review(NEW.actor_id,s.id) THEN RAISE EXCEPTION 'actor not authorised for step'; END IF;
 IF s.maker_checker AND NEW.actor_id IN (r.requested_by,maker) THEN RAISE EXCEPTION 'maker cannot decide own request'; END IF;
 IF r.subject_type='listing_review' AND NEW.action IN ('approve','reject','return') AND r.assigned_to IS DISTINCT FROM NEW.actor_id AND NOT (owner_actor AND s.allow_owner_override) THEN RAISE EXCEPTION 'assigned listing reviewer required'; END IF;
 IF r.subject_type='listing_review' AND NEW.action='approve' THEN
   IF NOT EXISTS(SELECT 1 FROM financial_rule_versions WHERE id=lv.financial_rule_version_id AND status='approved' AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now())) THEN RAISE EXCEPTION 'approved effective financial rules required'; END IF;
   IF (SELECT outcome FROM listing_market_assessments WHERE listing_version_id=lv.id ORDER BY created_at DESC,id DESC LIMIT 1) IS DISTINCT FROM 'acceptable' THEN RAISE EXCEPTION 'acceptable market assessment required'; END IF;
   IF NOT EXISTS(SELECT 1 FROM parties p JOIN users u ON u.id=p.user_id JOIN party_roles pr ON pr.party_id=p.id AND pr.role_code='manager' AND pr.status='active' JOIN manager_profiles mp ON mp.party_id=p.id WHERE p.id=l.manager_party_id AND p.status='active' AND p.kyc_status='approved' AND u.status='active' AND NOT EXISTS(SELECT 1 FROM party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('listing_block','account_suspension') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL)) THEN RAISE EXCEPTION 'manager no longer eligible'; END IF;
   IF EXISTS(SELECT 1 FROM country_restrictions c WHERE ((c.country_id=lv.origin_country_id AND c.restriction_type IN ('shipment_origin','all')) OR (c.country_id=lv.destination_country_id AND c.restriction_type IN ('shipment_destination','all'))) AND c.effective_from<=now() AND (c.effective_to IS NULL OR c.effective_to>now()) AND c.revoked_at IS NULL) THEN RAISE EXCEPTION 'restricted shipment country'; END IF;
   IF EXISTS(SELECT 1 FROM listing_deposit_waivers WHERE listing_version_id=lv.id) OR EXISTS(SELECT 1 FROM listing_parties WHERE listing_version_id=lv.id AND is_shareholder) THEN RAISE EXCEPTION 'shareholder and waiver rules not activated'; END IF;
 END IF;
 IF r.subject_type='treasury_funding' AND NEW.action IN ('approve','reject','return') THEN
   IF NOT treasury_staff(NEW.actor_id) OR NEW.actor_id=fr.requested_by OR (r.assigned_to IS DISTINCT FROM NEW.actor_id AND NOT (owner_actor AND s.allow_owner_override)) THEN RAISE EXCEPTION 'independent assigned finance reviewer required'; END IF;
   IF NEW.action='approve' THEN PERFORM treasury_validate_overdue(fr.listing_id,fr.listing_version_id,fr.amount_cents); END IF;
 END IF;
 IF NEW.action IN ('assign','unassign') THEN
   IF r.assigned_to IS NOT NULL AND r.assigned_to<>NEW.actor_id AND NOT owner_actor THEN RAISE EXCEPTION 'assignment belongs to another reviewer'; END IF;
   IF NEW.action='assign' AND NOT common_can_review(NEW.assignee_id,s.id) THEN RAISE EXCEPTION 'assignee not eligible'; END IF;
   UPDATE approval_requests SET assigned_to=NEW.assignee_id,version=version+1 WHERE id=r.id;
 ELSIF NEW.action='cancel' THEN
   IF NOT owner_actor THEN RAISE EXCEPTION 'only owner cancels approval request'; END IF;
   UPDATE approval_requests SET status='cancelled',decided_at=now(),version=version+1 WHERE id=r.id;
 ELSE
   IF r.assigned_to IS NOT NULL AND r.assigned_to<>NEW.actor_id AND NOT (owner_actor AND s.allow_owner_override) THEN RAISE EXCEPTION 'assigned reviewer required'; END IF;
   IF NEW.action='approve' THEN
     SELECT count(*) INTO votes FROM approval_actions WHERE request_id=r.id AND step_id=s.id AND action='approve';
     IF votes>=s.required_approvals THEN
       SELECT id INTO next_step FROM approval_workflow_steps WHERE workflow_id=r.workflow_id AND sequence_no>s.sequence_no ORDER BY sequence_no LIMIT 1;
       IF next_step IS NULL THEN
         UPDATE approval_requests SET status='approved',decided_at=now(),version=version+1 WHERE id=r.id;
       ELSE
         UPDATE approval_requests SET current_step_id=next_step,assigned_to=NULL,version=version+1 WHERE id=r.id;
       END IF;
     ELSE
       UPDATE approval_requests SET version=version+1 WHERE id=r.id;
     END IF;
   ELSE
     UPDATE approval_requests SET status=CASE NEW.action WHEN 'reject' THEN 'rejected' ELSE 'returned' END,decided_at=now(),version=version+1 WHERE id=r.id;
   END IF;
 END IF;
 IF r.subject_type='listing_review' THEN
   IF (SELECT status FROM approval_requests WHERE id=r.id)='approved' THEN
     PERFORM public.shareholder_lock_approval(r.id,NEW.actor_id);
     SELECT EXISTS(SELECT 1 FROM public.listing_deposit_waivers WHERE listing_version_id=lv.id) INTO has_waiver;
     due := public.broker_required_contribution_cents(lv.id);
     wallet_avail := public.broker_wallet_available_cents(l.manager_party_id);

     -- ADR 0026: When internal funding is enabled and no waiver applies, atomically transfer Wallet -> Escrow
     -- and transition straight to 'live', or auto-Return if the Wallet balance is short at approval time.
     IF NOT has_waiver AND public.internal_funding_enabled() THEN
       IF wallet_avail < due THEN
         UPDATE approval_requests SET status='returned',decided_at=now(),version=version+1 WHERE id=r.id;
         UPDATE listings SET status='returned',version=version+1 WHERE id=l.id;
         INSERT INTO listing_status_history(listing_id,previous_status,new_status,actor_id,reason)
         VALUES(l.id,l.status,'returned',NEW.actor_id,'insufficient_wallet_balance');
         INSERT INTO outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,payload)
         VALUES('listing.review_closed','listing',l.id,'listing:'||lv.id||':review_closed_wallet_short',
           jsonb_build_object('reason','insufficient_wallet_balance','requiredContributionCents',due::text,'walletAvailableCents',wallet_avail::text));
       ELSE
         UPDATE listings SET status='approved',approved_version_id=lv.id,version=version+1 WHERE id=l.id;
         INSERT INTO ledger_accounts(code,kind,listing_id) VALUES('escrow:'||l.id,'escrow',l.id) RETURNING id INTO esc_acct;
         SELECT id INTO w_acct FROM ledger_accounts WHERE party_id=l.manager_party_id AND kind='wallet' LIMIT 1;
         IF w_acct IS NOT NULL THEN
           jid := public.ledger_post(
             'listing_manager_funding',
             'auto-approve:'||l.id||':'||lv.id,
             jsonb_build_array(
               jsonb_build_object('account_id',w_acct,'amount_cents',(-due)::text),
               jsonb_build_object('account_id',esc_acct,'amount_cents',due::text)
             ),
             l.id::text,NULL,l.created_by
           );
           INSERT INTO public.contributions(listing_id,listing_version_id,source,party_id,source_account_id,amount_cents,ledger_transaction_id,created_by)
           VALUES(l.id,lv.id,'manager',l.manager_party_id,w_acct,due,jid,l.created_by) RETURNING id INTO cid;
           UPDATE listings SET status='live',live_at=now(),version=version+1 WHERE id=l.id;
           INSERT INTO outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,payload)
           VALUES('listing.funded','listing',l.id,'contribution:'||cid,jsonb_build_object('contributionId',cid,'autoTransferredOnApproval',true));
         END IF;
         INSERT INTO outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key) VALUES('listing.approved','listing',l.id,'listing:'||lv.id||':approved');
       END IF;
     ELSE
       UPDATE listings SET status='approved',approved_version_id=lv.id,version=version+1 WHERE id=l.id;
       INSERT INTO ledger_accounts(code,kind,listing_id) VALUES('escrow:'||l.id,'escrow',l.id);
       INSERT INTO outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key) VALUES('listing.approved','listing',l.id,'listing:'||lv.id||':approved');
       PERFORM public.shareholder_execute_stand_in(l.id,NEW.actor_id);
     END IF;
   ELSIF (SELECT status FROM approval_requests WHERE id=r.id) IN ('rejected','returned','cancelled') THEN
     UPDATE listings SET status=CASE WHEN (SELECT status FROM approval_requests WHERE id=r.id)='returned' THEN 'returned' ELSE 'rejected' END,version=version+1 WHERE id=l.id;
     INSERT INTO outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key) VALUES('listing.review_closed','listing',l.id,'listing:'||lv.id||':review_closed');
   END IF;
 END IF;
 IF r.subject_type='treasury_funding' THEN
   IF (SELECT status FROM approval_requests WHERE id=r.id)='approved' THEN UPDATE funding_requests SET status='approved' WHERE id=fr.id;
   ELSIF (SELECT status FROM approval_requests WHERE id=r.id) IN ('rejected','returned','cancelled') THEN UPDATE funding_requests SET status='rejected' WHERE id=fr.id; END IF;
 END IF;
 INSERT INTO audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(NEW.actor_id,'user','approval.'||NEW.action,'approval_request',r.id,jsonb_build_object('action_id',NEW.id,'step_id',s.id));
 RETURN NEW;
END $$;

GRANT EXECUTE ON FUNCTION
  public.broker_wallet_available_cents(uuid),
  public.broker_required_contribution_cents(uuid),
  public.broker_submission_eligibility(uuid)
TO shehnat_api_trade, shehnat_api_onboarding;

COMMIT;
