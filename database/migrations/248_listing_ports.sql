-- ADW-052: owner-managed ports, and optional loading and discharge ports on a
-- Listing. Each port must be in the Listing's origin or destination country.
BEGIN;
SET LOCAL search_path=public,pg_catalog;
-- code is the UN/LOCODE; its first two letters are the country.
CREATE TABLE public.ports (
 id uuid PRIMARY KEY DEFAULT uuidv7(),
 code char(5) NOT NULL UNIQUE CHECK(code ~ '^[A-Z]{2}[A-Z2-9]{3}$'),
 name varchar(100) NOT NULL CHECK(length(btrim(name))>0),
 country_id uuid NOT NULL REFERENCES public.countries(id) ON DELETE RESTRICT,
 is_active boolean NOT NULL DEFAULT true,
 version integer NOT NULL DEFAULT 1 CHECK(version>0),
 created_at timestamptz NOT NULL DEFAULT now(),
 updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX uq_ports_country_name ON public.ports(country_id,lower(btrim(name)));
REVOKE ALL ON public.ports FROM PUBLIC;

CREATE FUNCTION public.port_read(p_actor uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 PERFORM public.master_owner(p_actor);
 RETURN jsonb_build_object('items',(SELECT coalesce(jsonb_agg(to_jsonb(p) ORDER BY p.code),'[]'::jsonb) FROM public.ports p));
END $$;
REVOKE ALL ON FUNCTION public.port_read(uuid) FROM PUBLIC;

CREATE FUNCTION public.port_save(p_actor uuid,p_id uuid,p_version integer,p_code text,p_name text,p_country uuid,p_active boolean,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE old_row public.ports%ROWTYPE; r public.ports%ROWTYPE;
BEGIN
 PERFORM public.master_owner(p_actor);
 IF p_code IS NULL OR p_code !~ '^[A-Z]{2}[A-Z2-9]{3}$' OR length(btrim(coalesce(p_name,''))) NOT BETWEEN 1 AND 100 OR p_country IS NULL OR p_active IS NULL
  OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 OR (p_id IS NULL AND p_version IS NOT NULL) OR (p_id IS NOT NULL AND (p_version IS NULL OR p_version<1))
  THEN RAISE EXCEPTION 'invalid port' USING ERRCODE='22023'; END IF;
 IF p_id IS NULL THEN
  IF NOT EXISTS(SELECT 1 FROM public.countries WHERE id=p_country AND upper(iso2)=left(p_code,2)) THEN RAISE EXCEPTION 'port_country_mismatch' USING ERRCODE='23514'; END IF;
  INSERT INTO public.ports(code,name,country_id,is_active) VALUES(p_code,btrim(p_name),p_country,p_active) RETURNING * INTO r;
 ELSE
  SELECT * INTO old_row FROM public.ports WHERE id=p_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
  IF old_row.version<>p_version THEN RAISE EXCEPTION 'stale_version' USING ERRCODE='40001'; END IF;
  -- A port never moves: saved Listings point at it.
  IF old_row.code<>p_code OR old_row.country_id<>p_country THEN RAISE EXCEPTION 'immutable_code' USING ERRCODE='22023'; END IF;
  UPDATE public.ports SET name=btrim(p_name),is_active=p_active,version=version+1,updated_at=now() WHERE id=p_id RETURNING * INTO r;
 END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
 VALUES(p_actor,'user','master.port.save','ports',r.id,jsonb_build_object('before',CASE WHEN p_id IS NULL THEN NULL ELSE to_jsonb(old_row) END,'after',to_jsonb(r),'reason',btrim(p_reason)));
 RETURN to_jsonb(r);
END $$;
REVOKE ALL ON FUNCTION public.port_save(uuid,uuid,integer,text,text,uuid,boolean,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.port_read(uuid),public.port_save(uuid,uuid,integer,text,text,uuid,boolean,text) TO shehnat_api_staff_review;

ALTER TABLE public.listing_versions
 ADD COLUMN loading_port_id uuid REFERENCES public.ports(id) ON DELETE RESTRICT,
 ADD COLUMN discharge_port_id uuid REFERENCES public.ports(id) ON DELETE RESTRICT;

-- A new pick must be active. A port on the previous revision stays, even if it
-- was deactivated afterwards.
CREATE FUNCTION public.listing_version_port_guard() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF NEW.loading_port_id IS NOT NULL THEN
  PERFORM 1 FROM public.ports p WHERE p.id=NEW.loading_port_id AND p.country_id=NEW.origin_country_id AND (p.is_active OR EXISTS(
   SELECT 1 FROM public.listing_versions v WHERE v.listing_id=NEW.listing_id AND v.revision=NEW.revision-1 AND v.loading_port_id=p.id)) FOR SHARE;
  IF NOT FOUND THEN RAISE EXCEPTION 'invalid_port' USING ERRCODE='23514'; END IF;
 END IF;
 IF NEW.discharge_port_id IS NOT NULL THEN
  PERFORM 1 FROM public.ports p WHERE p.id=NEW.discharge_port_id AND p.country_id=NEW.destination_country_id AND (p.is_active OR EXISTS(
   SELECT 1 FROM public.listing_versions v WHERE v.listing_id=NEW.listing_id AND v.revision=NEW.revision-1 AND v.discharge_port_id=p.id)) FOR SHARE;
  IF NOT FOUND THEN RAISE EXCEPTION 'invalid_port' USING ERRCODE='23514'; END IF;
 END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.listing_version_port_guard() FROM PUBLIC;
CREATE TRIGGER listing_version_ports BEFORE INSERT OR UPDATE OF loading_port_id,discharge_port_id,origin_country_id,destination_country_id ON public.listing_versions
 FOR EACH ROW EXECUTE FUNCTION public.listing_version_port_guard();

-- Patch the two live writers of listing_versions (185 plan save, 042 terms copy)
-- in place. Each anchor must occur exactly once or the migration stops.
DO $patch$
DECLARE src text; n integer; patch record;
BEGIN
 FOR patch IN SELECT * FROM (VALUES
  ('public.trade_save_listing_plan(uuid,uuid,jsonb)',
   $a$cycle_days,financial_rule_version_id,terms_snapshot,created_by) VALUES(l.id,rev,$a$,
   $n$cycle_days,financial_rule_version_id,terms_snapshot,created_by,loading_port_id,discharge_port_id) VALUES(l.id,rev,$n$),
  ('public.trade_save_listing_plan(uuid,uuid,jsonb)',
   $a$'{"source":"manager_draft","planVersion":1}',p_actor) RETURNING id INTO v;$a$,
   $n$'{"source":"manager_draft","planVersion":1}',p_actor,(p_plan->>'loadingPortId')::uuid,(p_plan->>'dischargePortId')::uuid) RETURNING id INTO v;$n$),
  ('public.trade_respond_listing_terms(uuid,uuid,integer,uuid,text)',
   $a$financial_rule_version_id,terms_snapshot,created_by)$a$,
   $n$financial_rule_version_id,terms_snapshot,created_by,loading_port_id,discharge_port_id)$n$),
  ('public.trade_respond_listing_terms(uuid,uuid,integer,uuid,text)',
   $a$jsonb_build_object('acceptedOfferId',o.id::text),p_actor FROM public.listing_versions$a$,
   $n$jsonb_build_object('acceptedOfferId',o.id::text),p_actor,loading_port_id,discharge_port_id FROM public.listing_versions$n$)
 ) AS t(fn,anchor,replacement) LOOP
  src:=pg_get_functiondef(patch.fn::regprocedure);
  n:=(length(src)-length(replace(src,patch.anchor,'')))/length(patch.anchor);
  IF n<>1 THEN RAISE EXCEPTION 'listing port anchor missing in %',patch.fn; END IF;
  EXECUTE replace(src,patch.anchor,patch.replacement);
 END LOOP;
END $patch$;

-- What a Deal Broker may pick from: active ports of one country.
CREATE FUNCTION public.trade_port_options(p_actor uuid,p_country uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles r ON r.id=ur.role_id AND r.is_active JOIN public.role_permissions rp ON rp.role_id=r.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE u.id=p_actor AND u.account_type='customer' AND u.status='active' AND pm.code='listing.create')
 THEN RAISE EXCEPTION 'manager_required' USING ERRCODE='42501'; END IF;
 RETURN jsonb_build_object('items',(SELECT coalesce(jsonb_agg(jsonb_build_object('id',p.id,'code',p.code,'name',p.name) ORDER BY lower(p.name),p.id),'[]'::jsonb)
  FROM public.ports p WHERE p.country_id=p_country AND p.is_active));
END $$;
REVOKE ALL ON FUNCTION public.trade_port_options(uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.trade_port_options(uuid,uuid) TO shehnat_api_trade;

CREATE FUNCTION public.trade_port_name(p_port uuid) RETURNS text
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT name||' ('||code||')' FROM public.ports WHERE id=p_port
$$;
REVOKE ALL ON FUNCTION public.trade_port_name(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.trade_port_name(uuid) TO shehnat_api_trade;
COMMIT;
