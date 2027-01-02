-- ADW-052 phase 2: a Deal Broker may pick a Listing line's unit from the unit
-- master or type one. The line keeps the text, so nothing checks it on save.
BEGIN;
SET LOCAL search_path=public,pg_catalog;

CREATE FUNCTION public.trade_unit_options(p_actor uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles r ON r.id=ur.role_id AND r.is_active JOIN public.role_permissions rp ON rp.role_id=r.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE u.id=p_actor AND u.account_type='customer' AND u.status='active' AND pm.code='listing.create')
 THEN RAISE EXCEPTION 'manager_required' USING ERRCODE='42501'; END IF;
 RETURN jsonb_build_object('items',(SELECT coalesce(jsonb_agg(u.name ORDER BY lower(u.name),u.id),'[]'::jsonb)
  FROM public.units u WHERE u.is_active));
END $$;
REVOKE ALL ON FUNCTION public.trade_unit_options(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.trade_unit_options(uuid) TO shehnat_api_trade;
COMMIT;
