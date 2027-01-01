-- ADW-049 phase 2: a Listing line may name a product from the master. Optional:
-- description and unit stay the Listing's own text, so editing a product never
-- changes a saved or approved Listing.
BEGIN;
SET LOCAL search_path=public,pg_catalog;
ALTER TABLE public.shipment_items ADD COLUMN product_id uuid REFERENCES public.products(id) ON DELETE RESTRICT;

-- A new pick must be active. A product already on the draft stays, even if it
-- was deactivated afterwards.
CREATE FUNCTION public.trade_check_item_product(p_listing uuid,p_revision integer,p_product uuid) RETURNS void
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF p_product IS NULL THEN RETURN; END IF;
 IF EXISTS(SELECT 1 FROM public.products WHERE id=p_product AND is_active) THEN RETURN; END IF;
 IF EXISTS(SELECT 1 FROM public.listing_versions v JOIN public.shipments s ON s.listing_version_id=v.id
   JOIN public.shipment_items i ON i.shipment_id=s.id
   WHERE v.listing_id=p_listing AND v.revision=p_revision AND i.product_id=p_product) THEN RETURN; END IF;
 RAISE EXCEPTION 'invalid_product' USING ERRCODE='23514';
END $$;
REVOKE ALL ON FUNCTION public.trade_check_item_product(uuid,integer,uuid) FROM PUBLIC;

-- Patch the two live writers of shipment_items (185 plan save, 042 terms copy)
-- in place. Each anchor must occur exactly once or the migration stops.
DO $patch$
DECLARE src text; n integer; patch record;
BEGIN
 FOR patch IN SELECT * FROM (VALUES
  ('public.trade_save_listing_plan(uuid,uuid,jsonb)',
   $a$INSERT INTO public.shipment_items(shipment_id,description,quantity,unit) VALUES(sid,item->>'description',(item->>'quantity')::numeric,item->>'unit');$a$,
   $n$PERFORM public.trade_check_item_product(l.id,l.current_revision,(item->>'productId')::uuid);
 INSERT INTO public.shipment_items(shipment_id,description,quantity,unit,product_id) VALUES(sid,item->>'description',(item->>'quantity')::numeric,item->>'unit',(item->>'productId')::uuid);$n$),
  ('public.trade_respond_listing_terms(uuid,uuid,integer,uuid,text)',
   $a$INSERT INTO public.shipment_items(shipment_id,description,quantity,unit) SELECT sid,description,quantity,unit FROM$a$,
   $n$INSERT INTO public.shipment_items(shipment_id,description,quantity,unit,product_id) SELECT sid,description,quantity,unit,product_id FROM$n$)
 ) AS t(fn,anchor,replacement) LOOP
  src:=pg_get_functiondef(patch.fn::regprocedure);
  n:=(length(src)-length(replace(src,patch.anchor,'')))/length(patch.anchor);
  IF n<>1 THEN RAISE EXCEPTION 'listing item anchor missing in %',patch.fn; END IF;
  EXECUTE replace(src,patch.anchor,patch.replacement);
 END LOOP;
END $patch$;

-- What a Deal Broker may pick from: reference facts of active products only.
CREATE FUNCTION public.trade_product_options(p_actor uuid,p_search text) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE items jsonb; term text:=lower(btrim(coalesce(p_search,'')));
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles r ON r.id=ur.role_id AND r.is_active JOIN public.role_permissions rp ON rp.role_id=r.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE u.id=p_actor AND u.account_type='customer' AND u.status='active' AND pm.code='listing.create')
 THEN RAISE EXCEPTION 'manager_required' USING ERRCODE='42501'; END IF;
 IF length(term)>200 THEN RAISE EXCEPTION 'invalid search' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY lower(q.name),q.id),'[]'::jsonb) INTO items FROM (
  SELECT p.id,p.code,p.name,p.grade,p.unit,p.category_id FROM public.products p
  JOIN public.product_categories c ON c.id=p.category_id AND c.is_active
  WHERE p.is_active AND (term='' OR strpos(lower(p.code),term)>0 OR strpos(lower(p.name),term)>0 OR strpos(coalesce(p.hs_code,''),term)>0)
  ORDER BY lower(p.name),p.id LIMIT 51) q;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(items)>50 THEN items-50 ELSE items END,'hasMore',jsonb_array_length(items)>50);
END $$;
REVOKE ALL ON FUNCTION public.trade_product_options(uuid,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.trade_product_options(uuid,text) TO shehnat_api_trade;

-- The staff Listing review reads the items with the trade role's table grants,
-- which do not include the product master, so the name comes from a function.
CREATE FUNCTION public.trade_product_name(p_product uuid) RETURNS text
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT name||coalesce(' · '||grade,'') FROM public.products WHERE id=p_product
$$;
REVOKE ALL ON FUNCTION public.trade_product_name(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.trade_product_name(uuid) TO shehnat_api_trade;
COMMIT;
