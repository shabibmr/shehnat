BEGIN;
-- B08-07: exact actor/key/payload-bound discovery of a recorded withdrawal.
-- Missing evidence remains unresolved; never execute, cancel or release a hold.
CREATE FUNCTION public.investor_withdrawal_outcome(p_actor uuid,p_bank uuid,p_version integer,p_amount bigint,p_key text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pt uuid; prior public.withdrawals%ROWTYPE;
BEGIN
 IF p_bank IS NULL OR p_version IS NULL OR p_version<1 OR p_amount IS NULL OR p_amount NOT BETWEEN 1 AND 1000000000
 OR p_key IS NULL OR p_key !~ '^[A-Za-z0-9_.:-]{1,100}$' THEN
  RAISE EXCEPTION 'invalid withdrawal identity' USING ERRCODE='22023';
 END IF;
 SELECT p.id INTO pt FROM public.parties p JOIN public.users u ON u.id=p.user_id
 WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer';
 IF NOT FOUND THEN RAISE EXCEPTION 'customer required' USING ERRCODE='42501'; END IF;
 SELECT * INTO prior FROM public.withdrawals WHERE requested_by=p_actor AND party_id=pt AND request_key=p_key;
 IF NOT FOUND THEN
  RETURN jsonb_build_object('state','unresolved','receipt',NULL,'executionAuthorized',false);
 END IF;
 IF prior.bank_account_id IS DISTINCT FROM p_bank OR prior.bank_version IS DISTINCT FROM p_version
 OR prior.amount_cents IS DISTINCT FROM p_amount THEN
  RAISE EXCEPTION 'withdrawal identity conflict' USING ERRCODE='40001';
 END IF;
 RETURN jsonb_build_object('state','recorded','executionAuthorized',false,
  'receipt',jsonb_build_object('id',prior.id,'status',prior.status,'version',prior.version));
END $$;
REVOKE ALL ON FUNCTION public.investor_withdrawal_outcome(uuid,uuid,integer,bigint,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.investor_withdrawal_outcome(uuid,uuid,integer,bigint,text) TO shehnat_api_trade;
COMMIT;
