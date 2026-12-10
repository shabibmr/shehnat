BEGIN;
SET LOCAL search_path=public,pg_catalog;
-- Trusted backend binds the actor to its verified OIDC session.
CREATE FUNCTION trade_create_listing_draft(p_actor uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pid uuid; l public.listings%ROWTYPE;
BEGIN
 SELECT p.id INTO pid FROM public.parties p JOIN public.users u ON u.id=p.user_id JOIN public.manager_profiles m ON m.party_id=p.id JOIN public.party_roles pr ON pr.party_id=p.id AND pr.role_code='manager' AND pr.status='active'
 WHERE u.id=p_actor AND u.account_type='customer' AND u.status='active' AND p.status='active' AND p.kyc_status='approved'
 AND EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id AND r.is_active JOIN public.role_permissions rp ON rp.role_id=r.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=u.id AND ur.revoked_at IS NULL AND pm.code='listing.create')
 AND NOT EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('listing_block','account_suspension') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL)
 FOR UPDATE OF p;
 IF NOT FOUND THEN RAISE EXCEPTION 'manager_required' USING ERRCODE='42501'; END IF;
 INSERT INTO public.listings(manager_party_id,listing_number,created_by) VALUES(pid,uuidv7()::text,p_actor) RETURNING * INTO l;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','listing.create','listing',l.id);
 RETURN jsonb_build_object('id',l.id,'listing_number',l.listing_number,'status',l.status,'version',l.version);
END $$;
REVOKE ALL ON FUNCTION trade_create_listing_draft(uuid) FROM PUBLIC;
COMMIT;
