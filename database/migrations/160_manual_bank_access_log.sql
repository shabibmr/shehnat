BEGIN;
-- Issue #136: proof downloads appear in the document access log like other evidence.
-- Denied attempts are not logged yet: a row written before the refusal would roll back with it.
CREATE OR REPLACE FUNCTION public.manual_topup_proof(p_actor uuid,p_id uuid,p_request text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb; version_id uuid;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 SELECT jsonb_build_object('storage_key',v.storage_key,'encryption_key_id',v.encryption_key_id,'sha256',v.sha256,
   'mime_type',v.mime_type,'size_bytes',v.size_bytes::text)
 ,v.id INTO result,version_id FROM public.manual_topups t JOIN public.document_versions v ON v.id=t.proof_document_version_id WHERE t.id=p_id;
 IF result IS NULL THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 INSERT INTO public.document_access_logs(document_version_id,actor_id,action,request_id) VALUES(version_id,p_actor,'download',p_request);
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id)
 VALUES(p_actor,'user','manual_topup.proof_download','manual_topup',p_id,p_request);
 RETURN result;
END $$;
CREATE OR REPLACE FUNCTION public.bank_account_proof(p_actor uuid,p_id uuid,p_request text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb; version_id uuid;
BEGIN
 PERFORM public.bank_require_staff(p_actor);
 SELECT jsonb_build_object('storage_key',v.storage_key,'encryption_key_id',v.encryption_key_id,'sha256',v.sha256,
  'mime_type',v.mime_type,'size_bytes',v.size_bytes::text)
 ,v.id INTO result,version_id FROM public.party_bank_accounts b JOIN public.document_versions v ON v.id=b.proof_document_version_id
 JOIN public.documents d ON d.id=v.document_id AND d.owner_party_id=b.party_id AND d.status='active'
 WHERE b.id=p_id AND v.scan_status='clean';
 IF result IS NULL THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 INSERT INTO public.document_access_logs(document_version_id,actor_id,action,request_id) VALUES(version_id,p_actor,'download',p_request);
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id)
 VALUES(p_actor,'user','bank_account.proof_download','party_bank_account',p_id,p_request);
 RETURN result;
END $$;
CREATE OR REPLACE FUNCTION public.withdrawal_payout_proof(p_actor uuid,p_id uuid,p_request text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb; version_id uuid;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 SELECT jsonb_build_object('storage_key',v.storage_key,'encryption_key_id',v.encryption_key_id,'sha256',v.sha256,
   'mime_type',v.mime_type,'size_bytes',v.size_bytes::text)
 ,v.id INTO result,version_id FROM public.withdrawal_payouts p JOIN public.document_versions v ON v.id=p.proof_document_version_id WHERE p.withdrawal_id=p_id;
 IF result IS NULL THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 INSERT INTO public.document_access_logs(document_version_id,actor_id,action,request_id) VALUES(version_id,p_actor,'download',p_request);
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id)
 VALUES(p_actor,'user','withdrawal.proof_download','withdrawal',p_id,p_request);
 RETURN result;
END $$;
COMMIT;
