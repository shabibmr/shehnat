-- ADW-050 and ADW-051: owner-managed countries, and a reference list of
-- currencies. Money stays in USD; nothing reads the currency list for amounts.
BEGIN;
SET LOCAL search_path=public,pg_catalog;
ALTER TABLE public.countries
 ADD COLUMN version integer NOT NULL DEFAULT 1 CHECK(version>0),
 ADD COLUMN updated_at timestamptz NOT NULL DEFAULT now();
CREATE UNIQUE INDEX uq_countries_name ON public.countries(lower(btrim(name)));

CREATE TABLE public.currencies (
 id uuid PRIMARY KEY DEFAULT uuidv7(),
 code char(3) NOT NULL UNIQUE CHECK(code ~ '^[A-Z]{3}$'),
 name varchar(100) NOT NULL CHECK(length(btrim(name))>0),
 symbol varchar(8),
 minor_units smallint NOT NULL CHECK(minor_units BETWEEN 0 AND 4),
 is_active boolean NOT NULL DEFAULT true,
 version integer NOT NULL DEFAULT 1 CHECK(version>0),
 created_at timestamptz NOT NULL DEFAULT now(),
 updated_at timestamptz NOT NULL DEFAULT now(),
 CHECK(code<>'USD' OR (is_active AND minor_units=2))
);
CREATE UNIQUE INDEX uq_currencies_name ON public.currencies(lower(btrim(name)));
REVOKE ALL ON public.currencies FROM PUBLIC;
INSERT INTO public.currencies(code,name,symbol,minor_units) VALUES('USD','US Dollar','$',2);

-- Each country with the restriction types in force now.
CREATE FUNCTION public.country_read(p_actor uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 PERFORM public.master_owner(p_actor);
 RETURN jsonb_build_object('items',(SELECT coalesce(jsonb_agg(to_jsonb(c)||jsonb_build_object('restrictions',
   (SELECT coalesce(jsonb_agg(DISTINCT r.restriction_type ORDER BY r.restriction_type),'[]'::jsonb) FROM public.country_restrictions r
    WHERE r.country_id=c.id AND r.revoked_at IS NULL AND r.effective_from<=now() AND (r.effective_to IS NULL OR r.effective_to>now()))) ORDER BY c.name),'[]'::jsonb) FROM public.countries c));
END $$;
REVOKE ALL ON FUNCTION public.country_read(uuid) FROM PUBLIC;

CREATE FUNCTION public.country_save(p_actor uuid,p_id uuid,p_version integer,p_iso2 text,p_iso3 text,p_name text,p_phone text,p_active boolean,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE old_row public.countries%ROWTYPE; r public.countries%ROWTYPE;
BEGIN
 PERFORM public.master_owner(p_actor);
 IF p_iso2 IS NULL OR p_iso2 !~ '^[A-Z]{2}$' OR p_iso3 IS NULL OR p_iso3 !~ '^[A-Z]{3}$' OR length(btrim(coalesce(p_name,''))) NOT BETWEEN 1 AND 150
  OR (p_phone IS NOT NULL AND p_phone !~ '^\+[0-9]{1,4}(-[0-9]{1,4})?$') OR p_active IS NULL
  OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 OR (p_id IS NULL AND p_version IS NOT NULL) OR (p_id IS NOT NULL AND (p_version IS NULL OR p_version<1))
  THEN RAISE EXCEPTION 'invalid country' USING ERRCODE='22023'; END IF;
 IF p_id IS NULL THEN
  INSERT INTO public.countries(iso2,iso3,name,phone_code,is_active) VALUES(p_iso2,p_iso3,btrim(p_name),p_phone,p_active) RETURNING * INTO r;
 ELSE
  SELECT * INTO old_row FROM public.countries WHERE id=p_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
  IF old_row.version<>p_version THEN RAISE EXCEPTION 'stale_version' USING ERRCODE='40001'; END IF;
  IF old_row.iso2<>p_iso2 OR old_row.iso3<>p_iso3 THEN RAISE EXCEPTION 'immutable_code' USING ERRCODE='22023'; END IF;
  UPDATE public.countries SET name=btrim(p_name),phone_code=p_phone,is_active=p_active,version=version+1,updated_at=now() WHERE id=p_id RETURNING * INTO r;
 END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
 VALUES(p_actor,'user','master.country.save','countries',r.id,jsonb_build_object('before',CASE WHEN p_id IS NULL THEN NULL ELSE to_jsonb(old_row) END,'after',to_jsonb(r),'reason',btrim(p_reason)));
 RETURN to_jsonb(r);
END $$;
REVOKE ALL ON FUNCTION public.country_save(uuid,uuid,integer,text,text,text,text,boolean,text) FROM PUBLIC;

CREATE FUNCTION public.currency_read(p_actor uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 PERFORM public.master_owner(p_actor);
 RETURN jsonb_build_object('items',(SELECT coalesce(jsonb_agg(to_jsonb(c) ORDER BY c.code),'[]'::jsonb) FROM public.currencies c));
END $$;
REVOKE ALL ON FUNCTION public.currency_read(uuid) FROM PUBLIC;

CREATE FUNCTION public.currency_save(p_actor uuid,p_id uuid,p_version integer,p_code text,p_name text,p_symbol text,p_minor integer,p_active boolean,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE old_row public.currencies%ROWTYPE; r public.currencies%ROWTYPE;
BEGIN
 PERFORM public.master_owner(p_actor);
 IF p_code IS NULL OR p_code !~ '^[A-Z]{3}$' OR length(btrim(coalesce(p_name,''))) NOT BETWEEN 1 AND 100 OR length(coalesce(p_symbol,''))>8
  OR p_minor IS NULL OR p_minor NOT BETWEEN 0 AND 4 OR p_active IS NULL
  OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 OR (p_id IS NULL AND p_version IS NOT NULL) OR (p_id IS NOT NULL AND (p_version IS NULL OR p_version<1))
  THEN RAISE EXCEPTION 'invalid currency' USING ERRCODE='22023'; END IF;
 IF p_code='USD' AND NOT (p_active AND p_minor=2) THEN RAISE EXCEPTION 'usd_required' USING ERRCODE='23514'; END IF;
 IF p_id IS NULL THEN
  INSERT INTO public.currencies(code,name,symbol,minor_units,is_active) VALUES(p_code,btrim(p_name),nullif(btrim(p_symbol),''),p_minor,p_active) RETURNING * INTO r;
 ELSE
  SELECT * INTO old_row FROM public.currencies WHERE id=p_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
  IF old_row.version<>p_version THEN RAISE EXCEPTION 'stale_version' USING ERRCODE='40001'; END IF;
  IF old_row.code<>p_code THEN RAISE EXCEPTION 'immutable_code' USING ERRCODE='22023'; END IF;
  UPDATE public.currencies SET name=btrim(p_name),symbol=nullif(btrim(p_symbol),''),minor_units=p_minor,is_active=p_active,version=version+1,updated_at=now() WHERE id=p_id RETURNING * INTO r;
 END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
 VALUES(p_actor,'user','master.currency.save','currencies',r.id,jsonb_build_object('before',CASE WHEN p_id IS NULL THEN NULL ELSE to_jsonb(old_row) END,'after',to_jsonb(r),'reason',btrim(p_reason)));
 RETURN to_jsonb(r);
END $$;
REVOKE ALL ON FUNCTION public.currency_save(uuid,uuid,integer,text,text,text,integer,boolean,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.country_read(uuid),public.country_save(uuid,uuid,integer,text,text,text,text,boolean,text),
 public.currency_read(uuid),public.currency_save(uuid,uuid,integer,text,text,text,integer,boolean,text) TO shehnat_api_staff_review;
COMMIT;
