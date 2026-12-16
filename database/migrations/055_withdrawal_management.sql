BEGIN;
SET LOCAL search_path=public,pg_catalog;
ALTER TABLE withdrawals ADD COLUMN request_key text, ADD COLUMN bank_version integer, ADD COLUMN bank_name_snapshot text, ADD COLUMN bank_last_four_snapshot text, ADD COLUMN finance_approved_by uuid REFERENCES users(id), ADD COLUMN owner_approved_by uuid REFERENCES users(id), ADD COLUMN decision_reason text;
CREATE UNIQUE INDEX uq_withdrawal_request_key ON withdrawals(requested_by,request_key) WHERE request_key IS NOT NULL;
INSERT INTO system_settings(key,value,value_type,category,is_editable) VALUES('finance.withdrawal_requests_enabled','false','boolean','finance',false) ON CONFLICT(key) DO NOTHING;
CREATE FUNCTION public.withdrawal_requests_enabled() RETURNS boolean LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$ SELECT coalesce((SELECT value='true'::jsonb FROM public.system_settings WHERE key='finance.withdrawal_requests_enabled'),false) $$;
CREATE OR REPLACE FUNCTION public.ledger_guard_withdrawal() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE h public.fund_holds%ROWTYPE;
BEGIN
 IF NEW.status NOT IN ('pending','review','approved','rejected') OR NEW.provider_code IS NOT NULL OR NEW.provider_payout_ref IS NOT NULL THEN RAISE EXCEPTION 'external withdrawal payout disabled'; END IF;
 SELECT * INTO h FROM public.fund_holds WHERE id=NEW.fund_hold_id;
 IF h.party_id IS DISTINCT FROM NEW.party_id OR h.hold_type IS DISTINCT FROM 'withdrawal' OR h.amount_cents IS DISTINCT FROM NEW.amount_cents OR h.status IS DISTINCT FROM (CASE WHEN NEW.status='rejected' THEN 'released' ELSE 'held' END) THEN RAISE EXCEPTION 'withdrawal hold mismatch'; END IF;
 IF TG_OP='INSERT' THEN
 IF NEW.status<>'pending' OR NEW.finance_approved_by IS NOT NULL OR NEW.owner_approved_by IS NOT NULL THEN RAISE EXCEPTION 'invalid initial withdrawal'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.party_bank_accounts b WHERE b.id=NEW.bank_account_id AND b.party_id=NEW.party_id AND b.is_active AND b.verification_status='verified') THEN RAISE EXCEPTION 'withdrawal bank account not verified'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.parties p JOIN public.users u ON u.id=p.user_id WHERE p.id=NEW.party_id AND u.id=NEW.requested_by AND u.status='active') THEN RAISE EXCEPTION 'withdrawal requester mismatch'; END IF;
 ELSE
 IF (to_jsonb(OLD)-'status'-'version'-'finance_approved_by'-'owner_approved_by'-'decision_reason') IS DISTINCT FROM (to_jsonb(NEW)-'status'-'version'-'finance_approved_by'-'owner_approved_by'-'decision_reason') OR NEW.version<>OLD.version+1 THEN RAISE EXCEPTION 'withdrawal identity immutable'; END IF;
 IF NOT ((OLD.status='pending' AND NEW.status IN ('review','approved','rejected')) OR (OLD.status='review' AND NEW.status IN ('approved','rejected')) OR (OLD.status='approved' AND NEW.status='rejected')) THEN RAISE EXCEPTION 'invalid withdrawal transition'; END IF;
 IF OLD.finance_approved_by IS NOT NULL AND NEW.finance_approved_by IS DISTINCT FROM OLD.finance_approved_by THEN RAISE EXCEPTION 'finance decision immutable'; END IF;
 IF OLD.owner_approved_by IS NOT NULL AND NEW.owner_approved_by IS DISTINCT FROM OLD.owner_approved_by THEN RAISE EXCEPTION 'owner decision immutable'; END IF;
 END IF;
 IF NEW.status='approved' AND (NEW.finance_approved_by IS NULL OR (NEW.amount_cents>=1000000 AND (NEW.owner_approved_by IS NULL OR NEW.owner_approved_by=NEW.finance_approved_by))) THEN RAISE EXCEPTION 'independent approval required'; END IF;
 RETURN NEW;
END $$;
CREATE FUNCTION public.withdrawal_request(p_actor uuid,p_bank uuid,p_amount bigint,p_key text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pt public.parties%ROWTYPE; b public.party_bank_accounts%ROWTYPE; w uuid; h uuid; j uuid; hid uuid; r public.withdrawals%ROWTYPE; snapshot bytea;
BEGIN
 IF p_amount IS NULL OR p_amount NOT BETWEEN 1 AND 1000000000 OR p_key IS NULL OR p_key !~ '^[A-Za-z0-9_.:-]{1,100}$' THEN RAISE EXCEPTION 'invalid withdrawal' USING ERRCODE='22023'; END IF;
 SELECT p.* INTO pt FROM public.parties p JOIN public.users u ON u.id=p.user_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer' FOR UPDATE OF p;
 IF NOT FOUND THEN RAISE EXCEPTION 'customer required' USING ERRCODE='42501'; END IF;
 SELECT * INTO r FROM public.withdrawals WHERE requested_by=p_actor AND request_key=p_key;
 IF FOUND THEN
 IF r.bank_account_id<>p_bank OR r.amount_cents<>p_amount THEN RAISE EXCEPTION 'idempotency conflict' USING ERRCODE='40001'; END IF;
 RETURN jsonb_build_object('id',r.id,'status',r.status,'version',r.version,'replayed',true);
 END IF;
 IF NOT public.withdrawal_requests_enabled() THEN RAISE EXCEPTION 'withdrawal requests disabled' USING ERRCODE='55000'; END IF;
 IF pt.status<>'active' OR pt.kyc_status<>'approved' OR EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=pt.id AND x.restriction_type IN ('withdrawal_block','wallet_hold','account_suspension') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL) THEN RAISE EXCEPTION 'withdrawal restricted' USING ERRCODE='42501'; END IF;
 SELECT * INTO b FROM public.party_bank_accounts WHERE id=p_bank AND party_id=pt.id AND is_active AND verification_status='verified' FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'verified bank required' USING ERRCODE='42501'; END IF;
 IF EXISTS(SELECT 1 FROM public.country_restrictions x WHERE x.country_id=b.bank_country_id AND x.restriction_type IN ('banking','all') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.revoked_at IS NULL) THEN RAISE EXCEPTION 'bank country restricted' USING ERRCODE='42501'; END IF;
 w:=public.ensure_party_wallet(pt.id);
 INSERT INTO public.ledger_accounts(code,kind,party_id) VALUES('withdrawal_hold:'||pt.id,'withdrawal_hold',pt.id) ON CONFLICT DO NOTHING;
 SELECT id INTO h FROM public.ledger_accounts WHERE party_id=pt.id AND kind='withdrawal_hold';
 j:=public.ledger_post('withdrawal_hold','withdrawal:'||p_actor||':'||p_key,jsonb_build_array(jsonb_build_object('account_id',w,'amount_cents',(-p_amount)::text),jsonb_build_object('account_id',h,'amount_cents',p_amount::text)),NULL,NULL,p_actor);
 INSERT INTO public.fund_holds(party_id,hold_type,amount_cents,wallet_account_id,hold_account_id,hold_transaction_id,reason) VALUES(pt.id,'withdrawal',p_amount,w,h,j,'Withdrawal request') RETURNING id INTO hid;
 -- Snapshot only the existing ciphertext envelopes; never decrypt or accept destination data from the client.
 snapshot:=convert_to(jsonb_build_object('accountCiphertext',encode(b.account_number_encrypted,'base64'),'ibanCiphertext',encode(b.iban_encrypted,'base64'),'bankAccountId',b.id,'bankVersion',b.version,'bankCountryId',b.bank_country_id,'swiftCode',b.swift_code,'fingerprint',b.account_fingerprint,'format','ciphertext-envelope-v1')::text,'UTF8');
 INSERT INTO public.withdrawals(party_id,bank_account_id,amount_cents,destination_snapshot_encrypted,encryption_key_id,destination_hash,fund_hold_id,requested_by,request_key,bank_version,bank_name_snapshot,bank_last_four_snapshot)
 VALUES(pt.id,b.id,p_amount,snapshot,b.encryption_key_id,encode(sha256(snapshot),'hex'),hid,p_actor,p_key,b.version,b.bank_name,b.account_last_four) RETURNING * INTO r;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','withdrawal.request','withdrawal',r.id);
 RETURN jsonb_build_object('id',r.id,'status',r.status,'version',r.version,'replayed',false,'ownerApprovalRequired',p_amount>=1000000);
END $$;
CREATE FUNCTION public.withdrawal_decide(p_actor uuid,p_id uuid,p_version integer,p_action text,p_reason text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE r public.withdrawals%ROWTYPE; h public.fund_holds%ROWTYPE; j uuid; is_finance boolean; is_owner boolean;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 is_owner:=public.common_is_owner(p_actor);
 SELECT EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active WHERE ur.user_id=p_actor AND ur.revoked_at IS NULL AND ro.code='finance') INTO is_finance;
 IF p_action IS NULL OR p_action NOT IN ('finance_approve','owner_approve','reject') OR p_version IS NULL OR p_version<1 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid decision' USING ERRCODE='22023'; END IF;
 SELECT * INTO r FROM public.withdrawals WHERE id=p_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF p_actor=r.requested_by THEN RAISE EXCEPTION 'independent decision required' USING ERRCODE='42501'; END IF;
 IF r.version<>p_version THEN RAISE EXCEPTION 'stale withdrawal' USING ERRCODE='40001'; END IF;
 IF p_action<>'reject' AND NOT EXISTS(SELECT 1 FROM public.party_bank_accounts b JOIN public.parties p ON p.id=b.party_id JOIN public.users u ON u.id=p.user_id WHERE b.id=r.bank_account_id AND b.party_id=r.party_id AND b.version=r.bank_version AND b.is_active AND b.verification_status='verified' AND p.status='active' AND p.kyc_status='approved' AND u.status='active' AND NOT EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('withdrawal_block','wallet_hold','account_suspension') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL) AND NOT EXISTS(SELECT 1 FROM public.country_restrictions x WHERE x.country_id=b.bank_country_id AND x.restriction_type IN ('banking','all') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.revoked_at IS NULL)) THEN RAISE EXCEPTION 'destination or eligibility changed' USING ERRCODE='40001'; END IF;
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
 ELSE RAISE EXCEPTION 'invalid withdrawal state' USING ERRCODE='40001'; END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','withdrawal.'||p_action,'withdrawal',r.id,jsonb_build_object('reason',btrim(p_reason),'version',r.version));
 RETURN jsonb_build_object('id',r.id,'status',r.status,'version',r.version);
END $$;
CREATE FUNCTION public.withdrawal_list(p_actor uuid,p_staff boolean,p_offset integer) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pt uuid; items jsonb;
BEGIN
 IF p_offset IS NULL OR p_offset NOT BETWEEN 0 AND 100000 OR p_staff IS NULL THEN RAISE EXCEPTION 'invalid pagination' USING ERRCODE='22023'; END IF;
 IF p_staff THEN PERFORM public.treasury_require_permission(p_actor); ELSE
 SELECT p.id INTO pt FROM public.parties p JOIN public.users u ON u.id=p.user_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer';
 IF NOT FOUND THEN RAISE EXCEPTION 'customer required' USING ERRCODE='42501'; END IF;
 END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.created_at DESC,q.id DESC),'[]'::jsonb) INTO items FROM (SELECT w.id,w.party_id,w.amount_cents::text,w.status,w.version,w.bank_name_snapshot,w.bank_last_four_snapshot,w.created_at,w.finance_approved_by,w.owner_approved_by,h.status hold_status FROM public.withdrawals w JOIN public.fund_holds h ON h.id=w.fund_hold_id WHERE p_staff OR w.party_id=pt ORDER BY w.created_at DESC,w.id DESC OFFSET p_offset LIMIT 101) q;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(items)>100 THEN items-100 ELSE items END,'hasMore',jsonb_array_length(items)>100,'externalPayoutEnabled',false);
END $$;
REVOKE ALL ON FUNCTION public.withdrawal_requests_enabled(),public.withdrawal_request(uuid,uuid,bigint,text),public.withdrawal_decide(uuid,uuid,integer,text,text),public.withdrawal_list(uuid,boolean,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.withdrawal_request(uuid,uuid,bigint,text),public.withdrawal_decide(uuid,uuid,integer,text,text),public.withdrawal_list(uuid,boolean,integer) TO shehnat_api_trade;
COMMIT;
