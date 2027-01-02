-- ADW-052: owner-managed units of measurement. Products and Listing lines keep
-- the unit as text, so renaming a unit changes no saved record.
BEGIN;
SET LOCAL search_path=public,pg_catalog;
CREATE TABLE public.units (
 id uuid PRIMARY KEY DEFAULT uuidv7(),
 code varchar(30) NOT NULL UNIQUE CHECK(code ~ '^[a-z][a-z0-9_-]{0,29}$'),
 name varchar(40) NOT NULL CHECK(length(btrim(name))>0),
 is_active boolean NOT NULL DEFAULT true,
 version integer NOT NULL DEFAULT 1 CHECK(version>0),
 created_at timestamptz NOT NULL DEFAULT now(),
 updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX uq_units_name ON public.units(lower(btrim(name)));
REVOKE ALL ON public.units FROM PUBLIC;

-- Units already typed on products.
INSERT INTO public.units(code,name)
SELECT 'unit-'||row_number() OVER (ORDER BY lower(name)),name
FROM (SELECT DISTINCT ON (lower(unit)) unit AS name FROM public.products ORDER BY lower(unit),unit) used;

CREATE FUNCTION public.unit_read(p_actor uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 PERFORM public.master_owner(p_actor);
 RETURN jsonb_build_object('items',(SELECT coalesce(jsonb_agg(to_jsonb(u) ORDER BY lower(u.name),u.id),'[]'::jsonb) FROM public.units u));
END $$;
REVOKE ALL ON FUNCTION public.unit_read(uuid) FROM PUBLIC;

CREATE FUNCTION public.unit_save(p_actor uuid,p_id uuid,p_version integer,p_code text,p_name text,p_active boolean,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE old_row public.units%ROWTYPE; r public.units%ROWTYPE;
BEGIN
 PERFORM public.master_owner(p_actor);
 IF p_code IS NULL OR p_code !~ '^[a-z][a-z0-9_-]{0,29}$' OR length(btrim(coalesce(p_name,''))) NOT BETWEEN 1 AND 40 OR p_active IS NULL
  OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 OR (p_id IS NULL AND p_version IS NOT NULL) OR (p_id IS NOT NULL AND (p_version IS NULL OR p_version<1))
  THEN RAISE EXCEPTION 'invalid unit' USING ERRCODE='22023'; END IF;
 IF p_id IS NULL THEN
  INSERT INTO public.units(code,name,is_active) VALUES(p_code,btrim(p_name),p_active) RETURNING * INTO r;
 ELSE
  SELECT * INTO old_row FROM public.units WHERE id=p_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
  IF old_row.version<>p_version THEN RAISE EXCEPTION 'stale_version' USING ERRCODE='40001'; END IF;
  IF old_row.code<>p_code THEN RAISE EXCEPTION 'immutable_code' USING ERRCODE='22023'; END IF;
  UPDATE public.units SET name=btrim(p_name),is_active=p_active,version=version+1,updated_at=now() WHERE id=p_id RETURNING * INTO r;
 END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
 VALUES(p_actor,'user','master.unit.save','units',r.id,jsonb_build_object('before',CASE WHEN p_id IS NULL THEN NULL ELSE to_jsonb(old_row) END,'after',to_jsonb(r),'reason',btrim(p_reason)));
 RETURN to_jsonb(r);
END $$;
REVOKE ALL ON FUNCTION public.unit_save(uuid,uuid,integer,text,text,boolean,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.unit_read(uuid),public.unit_save(uuid,uuid,integer,text,text,boolean,text) TO shehnat_api_staff_review;

-- A product's unit must be an active unit. One it already has stays, even if the
-- unit is later deactivated or renamed.
CREATE FUNCTION public.product_unit_guard() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF TG_OP='UPDATE' THEN
  IF NEW.unit=OLD.unit THEN RETURN NEW; END IF;
 END IF;
 PERFORM 1 FROM public.units WHERE name=NEW.unit AND is_active FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'invalid_unit' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.product_unit_guard() FROM PUBLIC;
CREATE TRIGGER product_unit BEFORE INSERT OR UPDATE OF unit ON public.products
 FOR EACH ROW EXECUTE FUNCTION public.product_unit_guard();
COMMIT;
