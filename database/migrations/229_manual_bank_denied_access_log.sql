BEGIN;
-- Issue #136 gap 8b (#196): a refused proof download of a known version is logged as 'denied'.
-- The proof functions raise on refusal, so a row written inside them would roll back with the error.
-- The API calls this function in its own statement after the refusal, outside that failed transaction.
CREATE FUNCTION public.manual_bank_proof_access_denied(p_actor uuid,p_kind text,p_id uuid,p_request text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE version_id uuid;
BEGIN
 IF p_actor IS NULL OR p_id IS NULL OR p_request IS NULL
  OR NOT EXISTS(SELECT 1 FROM public.users u WHERE u.id=p_actor AND u.status='active') THEN RETURN; END IF;
 IF p_kind='topup' THEN
  SELECT t.proof_document_version_id INTO version_id FROM public.manual_topups t WHERE t.id=p_id;
 ELSIF p_kind='bank_account' THEN
  SELECT v.id INTO version_id FROM public.party_bank_accounts b JOIN public.document_versions v ON v.id=b.proof_document_version_id
   JOIN public.documents d ON d.id=v.document_id AND d.owner_party_id=b.party_id AND d.status='active'
   WHERE b.id=p_id AND v.scan_status='clean';
 ELSIF p_kind='payout' THEN
  SELECT p.proof_document_version_id INTO version_id FROM public.withdrawal_payouts p WHERE p.withdrawal_id=p_id;
 END IF;
 IF version_id IS NULL THEN RETURN; END IF;
 INSERT INTO public.document_access_logs(document_version_id,actor_id,action,request_id) VALUES(version_id,p_actor,'denied',p_request);
END $$;
REVOKE ALL ON FUNCTION public.manual_bank_proof_access_denied(uuid,text,uuid,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.manual_bank_proof_access_denied(uuid,text,uuid,text) TO shehnat_api_trade;
COMMIT;
