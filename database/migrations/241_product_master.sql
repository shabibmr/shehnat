-- ADW-049: owner-managed product master. Reference data only; prices and
-- counterparties stay on the Listing.
BEGIN;
SET LOCAL search_path=public,pg_catalog;
CREATE TABLE public.products (
 id uuid PRIMARY KEY DEFAULT uuidv7(),
 code varchar(30) NOT NULL UNIQUE CHECK(code ~ '^[a-z][a-z0-9_-]{0,29}$'),
 name varchar(200) NOT NULL CHECK(length(btrim(name))>0),
 category_id uuid NOT NULL REFERENCES public.product_categories(id) ON DELETE RESTRICT,
 unit varchar(40) NOT NULL CHECK(length(btrim(unit))>0),
 description varchar(2000),
 hs_code varchar(12) CHECK(hs_code ~ '^[0-9]{6,12}$'),
 grade varchar(200),
 packaging varchar(200),
 net_weight_kg numeric(12,3) CHECK(net_weight_kg>0),
 origin_country_id uuid REFERENCES public.countries(id) ON DELETE RESTRICT,
 shelf_life_days integer CHECK(shelf_life_days BETWEEN 1 AND 3650),
 storage_conditions varchar(500),
 certificates text[] NOT NULL DEFAULT '{}' CHECK(cardinality(certificates)<=20),
 is_active boolean NOT NULL DEFAULT true,
 version integer NOT NULL DEFAULT 1 CHECK(version>0),
 created_at timestamptz NOT NULL DEFAULT now(),
 updated_at timestamptz NOT NULL DEFAULT now()
);
-- One product may exist in several grades.
CREATE UNIQUE INDEX uq_products_name_grade ON public.products(lower(btrim(name)),lower(btrim(coalesce(grade,''))));
CREATE INDEX ix_products_category ON public.products(category_id);
REVOKE ALL ON public.products FROM PUBLIC;

-- Exact decimals leave the database as text.
CREATE FUNCTION public.product_json(p public.products) RETURNS jsonb LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT to_jsonb(p)||jsonb_build_object('net_weight_kg',p.net_weight_kg::text)
$$;
REVOKE ALL ON FUNCTION public.product_json(public.products) FROM PUBLIC;

CREATE FUNCTION public.product_read(p_actor uuid,p_search text,p_category uuid,p_offset integer)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE items jsonb; term text:=lower(btrim(coalesce(p_search,'')));
BEGIN
 PERFORM public.master_owner(p_actor);
 IF p_offset IS NULL OR p_offset NOT BETWEEN 0 AND 100000 OR length(term)>200 THEN RAISE EXCEPTION 'invalid search' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(public.product_json(p) ORDER BY lower(p.name),p.id),'[]'::jsonb) INTO items
 FROM public.products p JOIN (
  SELECT id FROM public.products
  WHERE (p_category IS NULL OR category_id=p_category)
   AND (term='' OR strpos(lower(code),term)>0 OR strpos(lower(name),term)>0 OR strpos(coalesce(hs_code,''),term)>0)
  ORDER BY lower(name),id OFFSET p_offset LIMIT 101
 ) page ON page.id=p.id;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(items)>100 THEN items-100 ELSE items END,'hasMore',jsonb_array_length(items)>100);
END $$;
REVOKE ALL ON FUNCTION public.product_read(uuid,text,uuid,integer) FROM PUBLIC;

-- p_fields replaces every editable field: an omitted optional field is cleared.
CREATE FUNCTION public.product_save(p_actor uuid,p_id uuid,p_version integer,p_fields jsonb,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE old_row public.products%ROWTYPE; r public.products%ROWTYPE; certs text[];
BEGIN
 PERFORM public.master_owner(p_actor);
 IF length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 OR (p_id IS NULL AND p_version IS NOT NULL) OR (p_id IS NOT NULL AND (p_version IS NULL OR p_version<1))
  OR jsonb_typeof(p_fields) IS DISTINCT FROM 'object' OR jsonb_typeof(p_fields->'active') IS DISTINCT FROM 'boolean'
  OR coalesce(jsonb_typeof(p_fields->'certificates'),'array')<>'array' THEN RAISE EXCEPTION 'invalid product' USING ERRCODE='22023'; END IF;
 SELECT coalesce(array_agg(btrim(value) ORDER BY ordinality),'{}') INTO certs
 FROM jsonb_array_elements_text(coalesce(p_fields->'certificates','[]'::jsonb)) WITH ORDINALITY;
 IF EXISTS(SELECT 1 FROM unnest(certs) c WHERE c IS NULL OR length(c) NOT BETWEEN 1 AND 100) THEN RAISE EXCEPTION 'invalid certificate' USING ERRCODE='22023'; END IF;

 r.code:=p_fields->>'code';
 r.name:=btrim(p_fields->>'name');
 r.category_id:=(p_fields->>'categoryId')::uuid;
 r.unit:=btrim(p_fields->>'unit');
 r.description:=nullif(btrim(p_fields->>'description'),'');
 r.hs_code:=nullif(btrim(p_fields->>'hsCode'),'');
 r.grade:=nullif(btrim(p_fields->>'grade'),'');
 r.packaging:=nullif(btrim(p_fields->>'packaging'),'');
 r.net_weight_kg:=(p_fields->>'netWeightKg')::numeric;
 r.origin_country_id:=(p_fields->>'originCountryId')::uuid;
 r.shelf_life_days:=(p_fields->>'shelfLifeDays')::integer;
 r.storage_conditions:=nullif(btrim(p_fields->>'storageConditions'),'');
 r.certificates:=certs;
 r.is_active:=(p_fields->>'active')::boolean;

 IF p_id IS NOT NULL THEN
  SELECT * INTO old_row FROM public.products WHERE id=p_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
  IF old_row.version<>p_version THEN RAISE EXCEPTION 'stale_version' USING ERRCODE='40001'; END IF;
  IF old_row.code IS DISTINCT FROM r.code THEN RAISE EXCEPTION 'immutable_code' USING ERRCODE='22023'; END IF;
 END IF;

 -- The share lock serializes with category deactivation.
 PERFORM 1 FROM public.product_categories WHERE id=r.category_id AND (is_active OR NOT r.is_active) FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'invalid_category' USING ERRCODE='23514'; END IF;
 IF r.origin_country_id IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.countries WHERE id=r.origin_country_id) THEN RAISE EXCEPTION 'invalid country' USING ERRCODE='22023'; END IF;

 IF p_id IS NULL THEN
  INSERT INTO public.products(code,name,category_id,unit,description,hs_code,grade,packaging,net_weight_kg,origin_country_id,shelf_life_days,storage_conditions,certificates,is_active)
  VALUES(r.code,r.name,r.category_id,r.unit,r.description,r.hs_code,r.grade,r.packaging,r.net_weight_kg,r.origin_country_id,r.shelf_life_days,r.storage_conditions,r.certificates,r.is_active)
  RETURNING * INTO r;
 ELSE
  UPDATE public.products SET name=r.name,category_id=r.category_id,unit=r.unit,description=r.description,hs_code=r.hs_code,grade=r.grade,packaging=r.packaging,
   net_weight_kg=r.net_weight_kg,origin_country_id=r.origin_country_id,shelf_life_days=r.shelf_life_days,storage_conditions=r.storage_conditions,
   certificates=r.certificates,is_active=r.is_active,version=version+1,updated_at=now()
  WHERE id=p_id RETURNING * INTO r;
 END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
 VALUES(p_actor,'user','master.product.save','products',r.id,jsonb_build_object('before',CASE WHEN p_id IS NULL THEN NULL ELSE public.product_json(old_row) END,'after',public.product_json(r),'reason',btrim(p_reason)));
 RETURN public.product_json(r);
END $$;
REVOKE ALL ON FUNCTION public.product_save(uuid,uuid,integer,jsonb,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.product_read(uuid,text,uuid,integer),public.product_save(uuid,uuid,integer,jsonb,text) TO shehnat_api_staff_review;

CREATE FUNCTION public.product_category_in_use_guard() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF EXISTS(SELECT 1 FROM public.products WHERE category_id=OLD.id AND is_active) THEN RAISE EXCEPTION 'active_children' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.product_category_in_use_guard() FROM PUBLIC;
CREATE TRIGGER product_category_in_use BEFORE UPDATE OF is_active ON public.product_categories
 FOR EACH ROW WHEN (OLD.is_active AND NOT NEW.is_active) EXECUTE FUNCTION public.product_category_in_use_guard();
COMMIT;
