BEGIN;
-- B08-10/15/16: an independent staff member can cancel an approved withdrawal
-- before any transfer is recorded, and the hold is released once. The investor
-- client has no command here. Provider payout references stay disabled.

CREATE OR REPLACE FUNCTION public.ledger_guard_withdrawal() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE h public.fund_holds%ROWTYPE; p public.withdrawal_payouts%ROWTYPE;
BEGIN
 IF NEW.status NOT IN ('pending','review','approved','rejected','processing','paid','failed','cancelled') OR NEW.provider_code IS NOT NULL OR NEW.provider_payout_ref IS NOT NULL THEN RAISE EXCEPTION 'external withdrawal payout disabled'; END IF;
 SELECT * INTO h FROM public.fund_holds WHERE id=NEW.fund_hold_id;
 IF h.party_id IS DISTINCT FROM NEW.party_id OR h.hold_type IS DISTINCT FROM 'withdrawal' OR h.amount_cents IS DISTINCT FROM NEW.amount_cents
  OR h.status IS DISTINCT FROM (CASE WHEN NEW.status IN ('rejected','failed','cancelled') THEN 'released' WHEN NEW.status='paid' THEN 'consumed' ELSE 'held' END) THEN RAISE EXCEPTION 'withdrawal hold mismatch'; END IF;
 IF TG_OP='INSERT' THEN
  IF NEW.status<>'pending' OR NEW.finance_approved_by IS NOT NULL OR NEW.owner_approved_by IS NOT NULL THEN RAISE EXCEPTION 'invalid initial withdrawal'; END IF;
  IF NOT EXISTS(SELECT 1 FROM public.party_bank_accounts b WHERE b.id=NEW.bank_account_id AND b.party_id=NEW.party_id AND b.is_active AND b.verification_status='verified') THEN RAISE EXCEPTION 'withdrawal bank account not verified'; END IF;
  IF NOT EXISTS(SELECT 1 FROM public.parties pa JOIN public.users u ON u.id=pa.user_id WHERE pa.id=NEW.party_id AND u.id=NEW.requested_by AND u.status='active') THEN RAISE EXCEPTION 'withdrawal requester mismatch'; END IF;
 ELSE
  IF (to_jsonb(OLD)-'status'-'version'-'finance_approved_by'-'owner_approved_by'-'decision_reason') IS DISTINCT FROM (to_jsonb(NEW)-'status'-'version'-'finance_approved_by'-'owner_approved_by'-'decision_reason') OR NEW.version<>OLD.version+1 THEN RAISE EXCEPTION 'withdrawal identity immutable'; END IF;
  IF NOT ((OLD.status='pending' AND NEW.status IN ('review','approved','rejected')) OR (OLD.status='review' AND NEW.status IN ('approved','rejected'))
   OR (OLD.status='approved' AND NEW.status IN ('rejected','processing','cancelled')) OR (OLD.status='processing' AND NEW.status IN ('processing','approved','paid','failed','cancelled'))) THEN RAISE EXCEPTION 'invalid withdrawal transition'; END IF;
  IF OLD.finance_approved_by IS NOT NULL AND NEW.finance_approved_by IS DISTINCT FROM OLD.finance_approved_by THEN RAISE EXCEPTION 'finance decision immutable'; END IF;
  IF OLD.owner_approved_by IS NOT NULL AND NEW.owner_approved_by IS DISTINCT FROM OLD.owner_approved_by THEN RAISE EXCEPTION 'owner decision immutable'; END IF;
  IF OLD.status='processing' AND NEW.status='approved' AND EXISTS(SELECT 1 FROM public.withdrawal_payouts WHERE withdrawal_id=NEW.id)
  THEN RAISE EXCEPTION 'payout record mismatch'; END IF;
  IF NEW.status='cancelled' AND EXISTS(SELECT 1 FROM public.withdrawal_payouts WHERE withdrawal_id=NEW.id) THEN RAISE EXCEPTION 'payout record mismatch'; END IF;
  IF NEW.status IN ('processing','paid','failed') THEN
   SELECT * INTO p FROM public.withdrawal_payouts WHERE withdrawal_id=NEW.id;
   IF NOT FOUND OR (NEW.status='paid' AND (p.confirmed_by IS NULL OR p.failed_by IS NOT NULL))
    OR (NEW.status='failed' AND (p.confirmed_by IS NULL OR p.failed_by IS NULL))
    OR (NEW.status='processing' AND p.confirmed_by IS NOT NULL) THEN RAISE EXCEPTION 'payout record mismatch'; END IF;
  END IF;
 END IF;
 IF NEW.status='approved' AND (NEW.finance_approved_by IS NULL OR (NEW.amount_cents>=1000000 AND (NEW.owner_approved_by IS NULL OR NEW.owner_approved_by=NEW.finance_approved_by))) THEN RAISE EXCEPTION 'independent approval required'; END IF;
 RETURN NEW;
END $$;

CREATE OR REPLACE FUNCTION public.withdrawal_decide(p_actor uuid,p_id uuid,p_version integer,p_action text,p_reason text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE r public.withdrawals%ROWTYPE; h public.fund_holds%ROWTYPE; pay public.withdrawal_payouts%ROWTYPE; j uuid; is_finance boolean; is_owner boolean;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 is_owner:=public.common_is_owner(p_actor);
 SELECT EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active WHERE ur.user_id=p_actor AND ur.revoked_at IS NULL AND ro.code='finance') INTO is_finance;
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
END $$;

CREATE OR REPLACE FUNCTION public.withdrawal_payout_detail(p_actor uuid,p_id uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE w public.withdrawals%ROWTYPE; p public.withdrawal_payouts%ROWTYPE; party public.parties%ROWTYPE; on_ boolean; blocked text; mime text;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 SELECT * INTO w FROM public.withdrawals WHERE id=p_id;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO p FROM public.withdrawal_payouts WHERE withdrawal_id=w.id;
 SELECT * INTO party FROM public.parties WHERE id=w.party_id;
 SELECT mime_type INTO mime FROM public.document_versions WHERE id=p.proof_document_version_id;
 on_:=public.manual_payout_enabled();
 IF w.status IN ('approved','processing') THEN blocked:=public.withdrawal_payout_block(w); END IF;
 RETURN jsonb_build_object('id',w.id,'status',w.status,'version',w.version,'amountCents',w.amount_cents::text,'enabled',on_,
  'partyNumber',party.party_number,'partyName',party.display_name,'partyLegalName',concat_ws(' ',party.first_name,party.middle_name,party.last_name),
  'bankAccountId',w.bank_account_id,'bankVersion',w.bank_version,'bankName',w.bank_name_snapshot,'lastFour',w.bank_last_four_snapshot,'blockedReason',blocked,
  'bankReference',p.bank_reference,'sentOn',p.sent_on,'sentAt',p.sent_at,'sentByYou',coalesce(p.sent_by=p_actor,false),'claimedAt',p.claimed_at,'claimedByYou',coalesce(p.claimed_by=p_actor,false),'proofMimeType',mime,
  'failureReason',p.failure_reason,'failedByYou',coalesce(p.failed_by=p_actor,false),'confirmedAt',p.confirmed_at,
  'canClaim',on_ AND w.status='approved' AND blocked IS NULL,
  'canRelease',on_ AND w.status='processing' AND p.sent_by IS NULL AND coalesce(p.claimed_by=p_actor OR public.common_is_owner(p_actor),false),
  'canRecordSent',on_ AND w.status='processing' AND p.failed_by IS NULL AND coalesce(p.claimed_by=p_actor,false),
  'canRecordFailure',on_ AND w.status='processing' AND p.sent_by IS NOT NULL AND p.failed_by IS NULL,
  'canDismissFailure',on_ AND w.status='processing' AND p.failed_by IS NOT NULL AND public.common_is_owner(p_actor),
  'canConfirm',on_ AND w.status='processing' AND coalesce(p_actor<>coalesce(p.failed_by,p.sent_by),false) AND (p.failed_by IS NOT NULL OR blocked IS NULL),
  'canCancel',w.status IN ('approved','processing') AND p_actor<>w.requested_by
   AND p_actor IS DISTINCT FROM w.finance_approved_by AND p_actor IS DISTINCT FROM w.owner_approved_by
   AND NOT EXISTS(SELECT 1 FROM public.withdrawal_payouts s WHERE s.withdrawal_id=w.id AND (s.sent_by IS NOT NULL OR s.claimed_by=p_actor)));
END $$;

CREATE FUNCTION public.withdrawal_approval_history(p_actor uuid,p_id uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE items jsonb;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF NOT EXISTS(SELECT 1 FROM public.withdrawals WHERE id=p_id) THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT coalesce(jsonb_agg(jsonb_build_object(
   'id',q.id,'action',q.action,'createdAt',q.created_at,'actorId',q.actor_id,'reason',q.reason,'version',q.version
  ) ORDER BY q.created_at,q.id),'[]'::jsonb) INTO items
 FROM (
  SELECT a.id,a.action,a.created_at,a.actor_id,
   a.details->>'reason' AS reason,
   CASE WHEN a.details->>'version' ~ '^[1-9][0-9]{0,8}$' THEN (a.details->>'version')::integer END AS version
  FROM public.audit_logs a
  WHERE a.entity_type='withdrawal' AND a.entity_id=p_id AND a.actor_id IS NOT NULL
   AND a.action IN ('withdrawal.request','withdrawal.finance_approve','withdrawal.owner_approve','withdrawal.reject','withdrawal.cancel',
    'withdrawal.payout_claim','withdrawal.payout_release','withdrawal.payout_sent','withdrawal.payout_failed','withdrawal.payout_dismiss_failure','withdrawal.payout_confirm')
  ORDER BY a.created_at,a.id LIMIT 101
 ) q;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(items)>100 THEN items-100 ELSE items END,'hasMore',jsonb_array_length(items)>100);
END $$;

REVOKE ALL ON FUNCTION public.withdrawal_approval_history(uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.withdrawal_approval_history(uuid,uuid) TO shehnat_api_trade;
COMMIT;
