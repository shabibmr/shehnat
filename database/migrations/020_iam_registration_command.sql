BEGIN;
SET LOCAL search_path=public,pg_catalog;
-- Narrow registration command. Identity claims must come from the trusted
-- OIDC-verifying service, never from an unauthenticated database client.
CREATE FUNCTION iam_register_customer(p_issuer text,p_subject text,p_email text,p_first text,p_display text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE uid uuid; pid uuid; rid uuid;
BEGIN
 IF p_issuer IS NULL OR p_subject IS NULL OR p_email IS NULL OR p_first IS NULL OR p_display IS NULL OR length(p_issuer) NOT BETWEEN 1 AND 2048 OR length(p_subject) NOT BETWEEN 1 AND 255 OR length(btrim(p_email)) NOT BETWEEN 3 AND 254 OR position('@' IN p_email)=0 OR length(btrim(p_first)) NOT BETWEEN 1 AND 100 OR length(btrim(p_display)) NOT BETWEEN 1 AND 200 THEN RAISE EXCEPTION 'invalid registration'; END IF;
 SELECT id INTO rid FROM public.roles WHERE code='customer' AND is_active FOR SHARE;
 IF rid IS NULL THEN RAISE EXCEPTION 'customer role missing'; END IF;
 INSERT INTO public.users(email,password_hash,account_type,status,email_verified_at,oidc_issuer,oidc_subject)
 VALUES(lower(btrim(p_email)),'!external-oidc-disabled','customer','active',now(),p_issuer,p_subject) ON CONFLICT DO NOTHING RETURNING id INTO uid;
 IF uid IS NULL THEN RAISE EXCEPTION 'identity conflict' USING ERRCODE='23505'; END IF;
 INSERT INTO public.parties(user_id,party_number,first_name,display_name,status,kyc_status)
 VALUES(uid,left(uuidv7()::text,30),btrim(p_first),btrim(p_display),'active','not_submitted') RETURNING id INTO pid;
 INSERT INTO public.user_roles(user_id,role_id) VALUES(uid,rid);
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(uid,'user','registration','party',pid);
 RETURN jsonb_build_object('userId',uid,'partyId',pid);
END $$;
REVOKE ALL ON FUNCTION iam_register_customer(text,text,text,text,text) FROM PUBLIC;
COMMIT;
