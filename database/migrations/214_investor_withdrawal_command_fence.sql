BEGIN;
-- B01 reservation 214: internal explicit abandonment candidate. No HTTP
-- exposure or gate changes. Keep 190's read-only recorded/unresolved contract.
CREATE TABLE public.withdrawal_command_fences(
 actor_id uuid NOT NULL REFERENCES public.users(id),
 request_key text NOT NULL CHECK(request_key ~ '^[A-Za-z0-9_.:-]{1,100}$'),
 party_id uuid NOT NULL REFERENCES public.parties(id),
 bank_account_id uuid NOT NULL REFERENCES public.party_bank_accounts(id),
 bank_version integer NOT NULL CHECK(bank_version>=1),
 amount_cents bigint NOT NULL CHECK(amount_cents BETWEEN 1 AND 1000000000),
 created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 PRIMARY KEY(actor_id,request_key)
);
ALTER TABLE public.withdrawal_command_fences ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.withdrawal_command_fences FROM PUBLIC;
CREATE TRIGGER immutable_withdrawal_command_fence BEFORE UPDATE OR DELETE ON public.withdrawal_command_fences
 FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_withdrawal_command_fence_truncate BEFORE TRUNCATE ON public.withdrawal_command_fences
 FOR EACH STATEMENT EXECUTE FUNCTION public.common_reject_mutation();

CREATE FUNCTION public.investor_withdrawal_fence(p_actor uuid,p_bank uuid,p_version integer,p_amount bigint,p_key text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pt public.parties%ROWTYPE; prior public.withdrawals%ROWTYPE; f public.withdrawal_command_fences%ROWTYPE;
 has_withdrawal boolean; has_fence boolean;
BEGIN
 IF current_setting('transaction_isolation')<>'read committed' THEN
  RAISE EXCEPTION 'withdrawal requires read committed' USING ERRCODE='25001';
 END IF;
 IF p_bank IS NULL OR p_version IS NULL OR p_version<1 OR p_amount IS NULL OR p_amount NOT BETWEEN 1 AND 1000000000
 OR p_key IS NULL OR p_key !~ '^[A-Za-z0-9_.:-]{1,100}$' THEN
  RAISE EXCEPTION 'invalid withdrawal identity' USING ERRCODE='22023';
 END IF;
 -- Same party lock as both command entrypoints. Recheck the customer
 -- after acquisition; NOWAIT on the user row avoids waiting in an inverse
 -- IAM lock order. A competing revocation is unresolved, not a fence.
 SELECT p.* INTO pt FROM public.parties p JOIN public.users u ON u.id=p.user_id
 WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer' FOR UPDATE OF p;
 IF NOT FOUND THEN RAISE EXCEPTION 'customer required' USING ERRCODE='42501'; END IF;
 PERFORM 1 FROM public.users u WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer' FOR SHARE OF u NOWAIT;
 IF NOT FOUND THEN RAISE EXCEPTION 'customer required' USING ERRCODE='42501'; END IF;
 SELECT * INTO prior FROM public.withdrawals WHERE requested_by=p_actor AND request_key=p_key;
 has_withdrawal:=FOUND;
 SELECT * INTO f FROM public.withdrawal_command_fences WHERE actor_id=p_actor AND request_key=p_key;
 has_fence:=FOUND;
 IF has_withdrawal AND has_fence THEN
  RAISE EXCEPTION 'withdrawal identity inconsistent' USING ERRCODE='55000';
 END IF;
 IF has_withdrawal THEN
  IF prior.party_id IS DISTINCT FROM pt.id OR prior.bank_account_id IS DISTINCT FROM p_bank
    OR prior.bank_version IS DISTINCT FROM p_version OR prior.amount_cents IS DISTINCT FROM p_amount THEN
   RAISE EXCEPTION 'withdrawal identity conflict' USING ERRCODE='40001';
  END IF;
  RETURN jsonb_build_object('state','recorded','executionAuthorized',false,
   'receipt',jsonb_build_object('id',prior.id,'status',prior.status,'version',prior.version));
 END IF;
 IF has_fence THEN
  IF f.party_id IS DISTINCT FROM pt.id OR f.bank_account_id IS DISTINCT FROM p_bank
    OR f.bank_version IS DISTINCT FROM p_version OR f.amount_cents IS DISTINCT FROM p_amount THEN
   RAISE EXCEPTION 'withdrawal identity conflict' USING ERRCODE='40001';
  END IF;
 ELSE
  IF pt.status<>'active' THEN RAISE EXCEPTION 'customer required' USING ERRCODE='42501'; END IF;
  -- An inactive/stale bank may be abandoned, but never a foreign bank.
  -- Same party-before-bank ordering used by the reviewed command.
  PERFORM 1 FROM public.party_bank_accounts b WHERE b.id=p_bank AND b.party_id=pt.id FOR SHARE OF b;
  IF NOT FOUND THEN RAISE EXCEPTION 'customer required' USING ERRCODE='42501'; END IF;
  INSERT INTO public.withdrawal_command_fences(actor_id,request_key,party_id,bank_account_id,bank_version,amount_cents)
   VALUES(p_actor,p_key,pt.id,p_bank,p_version,p_amount);
 END IF;
 RETURN jsonb_build_object('state','fenced','executionAuthorized',false,'receipt',NULL);
END $$;

CREATE OR REPLACE FUNCTION public.withdrawal_request(p_actor uuid,p_bank uuid,p_amount bigint,p_key text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pt public.parties%ROWTYPE; b public.party_bank_accounts%ROWTYPE; w uuid; h uuid; j uuid; hid uuid; r public.withdrawals%ROWTYPE; snapshot bytea;
BEGIN
 IF current_setting('transaction_isolation')<>'read committed' THEN
  RAISE EXCEPTION 'withdrawal requires read committed' USING ERRCODE='25001';
 END IF;
 IF p_amount IS NULL OR p_amount NOT BETWEEN 1 AND 1000000000 OR p_key IS NULL OR p_key !~ '^[A-Za-z0-9_.:-]{1,100}$' THEN RAISE EXCEPTION 'invalid withdrawal' USING ERRCODE='22023'; END IF;
 SELECT p.* INTO pt FROM public.parties p JOIN public.users u ON u.id=p.user_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer' FOR UPDATE OF p;
 IF NOT FOUND THEN RAISE EXCEPTION 'customer required' USING ERRCODE='42501'; END IF;
 IF EXISTS(SELECT 1 FROM public.withdrawal_command_fences f WHERE f.actor_id=p_actor AND f.request_key=p_key) THEN
  RAISE EXCEPTION 'withdrawal command fenced' USING ERRCODE='40001';
 END IF;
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

CREATE OR REPLACE FUNCTION public.investor_withdrawal_reviewed(p_actor uuid,p_bank uuid,p_version integer,p_amount bigint,p_key text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pt uuid; prior public.withdrawals%ROWTYPE;
BEGIN
 IF current_setting('transaction_isolation')<>'read committed' THEN
  RAISE EXCEPTION 'withdrawal requires read committed' USING ERRCODE='25001';
 END IF;
 IF p_version IS NULL OR p_version<1 OR p_amount IS NULL OR p_amount NOT BETWEEN 1 AND 1000000000
 OR p_key IS NULL OR p_key !~ '^[A-Za-z0-9_.:-]{1,100}$' THEN RAISE EXCEPTION 'invalid withdrawal' USING ERRCODE='22023'; END IF;
 SELECT p.id INTO pt FROM public.parties p JOIN public.users u ON u.id=p.user_id
 WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer' FOR UPDATE OF p;
 IF NOT FOUND THEN RAISE EXCEPTION 'customer required' USING ERRCODE='42501'; END IF;
 IF EXISTS(SELECT 1 FROM public.withdrawal_command_fences f WHERE f.actor_id=p_actor AND f.request_key=p_key) THEN
  RAISE EXCEPTION 'withdrawal command fenced' USING ERRCODE='40001';
 END IF;
 SELECT * INTO prior FROM public.withdrawals WHERE requested_by=p_actor AND request_key=p_key;
 IF FOUND THEN
  IF prior.bank_account_id<>p_bank OR prior.amount_cents<>p_amount OR prior.bank_version IS DISTINCT FROM p_version
  THEN RAISE EXCEPTION 'idempotency conflict' USING ERRCODE='40001'; END IF;
  RETURN public.withdrawal_request(p_actor,p_bank,p_amount,p_key);
 END IF;
 IF NOT public.withdrawal_requests_enabled() THEN RAISE EXCEPTION 'withdrawal requests disabled' USING ERRCODE='55000'; END IF;
 PERFORM 1 FROM public.party_bank_accounts WHERE id=p_bank AND party_id=pt AND is_active
 AND verification_status='verified' AND version=p_version FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'bank review changed' USING ERRCODE='40001'; END IF;
 RETURN public.withdrawal_request(p_actor,p_bank,p_amount,p_key);
END $$;

-- Remove creation-time defaults on the new objects only; preserve other ACLs.
REVOKE ALL ON FUNCTION public.investor_withdrawal_fence(uuid,uuid,integer,bigint,text) FROM PUBLIC;
DO $$
DECLARE grantee_name text;
BEGIN
 FOR grantee_name IN
  SELECT DISTINCT r.rolname FROM pg_class c
  CROSS JOIN LATERAL aclexplode(coalesce(c.relacl,acldefault('r',c.relowner))) a
  JOIN pg_roles r ON r.oid=a.grantee
  WHERE c.oid='public.withdrawal_command_fences'::regclass AND a.grantee<>c.relowner
 LOOP
  EXECUTE format('REVOKE ALL ON TABLE public.withdrawal_command_fences FROM %I',grantee_name);
 END LOOP;
 FOR grantee_name IN
  SELECT DISTINCT r.rolname FROM pg_proc p
  CROSS JOIN LATERAL aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) a
  JOIN pg_roles r ON r.oid=a.grantee
  WHERE p.oid='public.investor_withdrawal_fence(uuid,uuid,integer,bigint,text)'::regprocedure AND a.grantee<>p.proowner
 LOOP
  EXECUTE format('REVOKE ALL ON FUNCTION public.investor_withdrawal_fence(uuid,uuid,integer,bigint,text) FROM %I',grantee_name);
 END LOOP;
END $$;
GRANT EXECUTE ON FUNCTION public.investor_withdrawal_fence(uuid,uuid,integer,bigint,text) TO shehnat_api_trade;
COMMIT;
