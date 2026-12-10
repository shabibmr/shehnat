BEGIN;
SET LOCAL search_path=public,pg_catalog;
-- Idempotent zero-balance account provisioning, no external credit or debit.
CREATE FUNCTION ensure_party_wallet(p_party uuid) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE wallet_id uuid;
BEGIN
 PERFORM id FROM public.parties WHERE id=p_party FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'party missing'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.parties p JOIN public.users u ON u.id=p.user_id WHERE p.id=p_party AND p.status='active' AND p.kyc_status='approved' AND u.status='active') OR NOT EXISTS(SELECT 1 FROM public.party_roles WHERE party_id=p_party AND role_code IN ('manager','investor') AND status='active') THEN RAISE EXCEPTION 'wallet eligibility required'; END IF;
 SELECT id INTO wallet_id FROM public.ledger_accounts WHERE party_id=p_party AND kind='wallet';
 IF NOT FOUND THEN
   INSERT INTO public.ledger_accounts(code,kind,party_id) VALUES('wallet:'||p_party,'wallet',p_party) RETURNING id INTO wallet_id;
 END IF;
 RETURN wallet_id;
END $$;
REVOKE ALL ON FUNCTION ensure_party_wallet(uuid) FROM PUBLIC;
CREATE FUNCTION provision_wallet_on_role() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
BEGIN
 IF NEW.status='active' AND NEW.role_code IN ('investor','manager') AND EXISTS(SELECT 1 FROM public.parties p JOIN public.users u ON u.id=p.user_id WHERE p.id=NEW.party_id AND p.kyc_status='approved' AND p.status='active' AND u.status='active') THEN PERFORM public.ensure_party_wallet(NEW.party_id); END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION provision_wallet_on_role() FROM PUBLIC;
CREATE TRIGGER provision_party_wallet AFTER INSERT OR UPDATE OF status ON party_roles FOR EACH ROW EXECUTE FUNCTION provision_wallet_on_role();
-- Backfill eligible existing parties only; never initialize a balance via a journal.
SELECT ensure_party_wallet(p.id) FROM parties p JOIN users u ON u.id=p.user_id WHERE p.status='active' AND p.kyc_status='approved' AND u.status='active' AND EXISTS(SELECT 1 FROM party_roles r WHERE r.party_id=p.id AND r.role_code IN ('investor','manager') AND r.status='active') ORDER BY p.id;
COMMIT;
