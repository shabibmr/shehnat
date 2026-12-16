BEGIN;
SET LOCAL search_path=public,pg_catalog;
ALTER TABLE public.product_categories ADD COLUMN version integer NOT NULL DEFAULT 1 CHECK(version>0);
ALTER TABLE public.expense_categories ADD COLUMN version integer NOT NULL DEFAULT 1 CHECK(version>0);
ALTER TABLE public.country_restrictions ADD COLUMN version integer NOT NULL DEFAULT 1 CHECK(version>0);
CREATE TABLE public.prohibited_goods (
 id uuid PRIMARY KEY DEFAULT uuidv7(),
 name varchar(200) NOT NULL CHECK(length(btrim(name))>0),
 reason text NOT NULL CHECK(length(btrim(reason)) BETWEEN 1 AND 1000),
 is_active boolean NOT NULL DEFAULT true,
 version integer NOT NULL DEFAULT 1 CHECK(version>0),
 created_at timestamptz NOT NULL DEFAULT now(),
 updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX uq_prohibited_goods_name ON public.prohibited_goods(lower(btrim(name)));
REVOKE ALL ON public.prohibited_goods FROM PUBLIC;
CREATE FUNCTION public.master_owner(p_actor uuid) RETURNS void LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner required' USING ERRCODE='42501'; END IF;
END $$;
REVOKE ALL ON FUNCTION public.master_owner(uuid) FROM PUBLIC;
CREATE FUNCTION public.master_read(p_actor uuid,p_kind text,p_offset integer)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE items jsonb; tbl text;
BEGIN
 PERFORM public.master_owner(p_actor);
 IF p_offset IS NULL OR p_offset NOT BETWEEN 0 AND 100000 THEN RAISE EXCEPTION 'invalid offset' USING ERRCODE='22023'; END IF;
 tbl:=CASE p_kind WHEN 'product-categories' THEN 'product_categories' WHEN 'expense-categories' THEN 'expense_categories' WHEN 'country-restrictions' THEN 'country_restrictions' WHEN 'prohibited-goods' THEN 'prohibited_goods' ELSE NULL END;
 IF tbl IS NULL THEN RAISE EXCEPTION 'invalid master' USING ERRCODE='22023'; END IF;
 EXECUTE format('SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id),''[]''::jsonb) FROM (SELECT * FROM public.%I ORDER BY id OFFSET $1 LIMIT 101) q',tbl) INTO items USING p_offset;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(items)>100 THEN items-100 ELSE items END,'hasMore',jsonb_array_length(items)>100);
END $$;
REVOKE ALL ON FUNCTION public.master_read(uuid,text,integer) FROM PUBLIC;
CREATE FUNCTION public.master_category_save(p_actor uuid,p_kind text,p_id uuid,p_version integer,p_code text,p_name text,p_parent uuid,p_active boolean,p_sort integer,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE tbl text; old_row jsonb; new_row jsonb; cycle_found boolean; parent_ok boolean; child_exists boolean;
BEGIN
 PERFORM public.master_owner(p_actor);
 tbl:=CASE p_kind WHEN 'product-categories' THEN 'product_categories' WHEN 'expense-categories' THEN 'expense_categories' ELSE NULL END;
 IF tbl IS NULL OR p_code IS NULL OR p_code !~ '^[a-z][a-z0-9_-]{0,29}$' OR length(btrim(coalesce(p_name,''))) NOT BETWEEN 1 AND 100 OR p_active IS NULL OR p_sort IS NULL OR p_sort NOT BETWEEN 0 AND 100000 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 OR (p_id IS NULL AND p_version IS NOT NULL) OR (p_id IS NOT NULL AND (p_version IS NULL OR p_version<1)) THEN RAISE EXCEPTION 'invalid category' USING ERRCODE='22023'; END IF;
 -- Serialize hierarchy edits, including concurrent reciprocal parent changes.
 PERFORM pg_advisory_xact_lock(45001,CASE p_kind WHEN 'product-categories' THEN 1 ELSE 2 END);
 IF p_id IS NOT NULL THEN
 EXECUTE format('SELECT to_jsonb(t) FROM public.%I t WHERE id=$1 FOR UPDATE',tbl) INTO old_row USING p_id;
 IF old_row IS NULL THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF (old_row->>'version')::integer<>p_version THEN RAISE EXCEPTION 'stale_version' USING ERRCODE='40001'; END IF;
 IF old_row->>'code'<>p_code THEN RAISE EXCEPTION 'immutable_code' USING ERRCODE='22023'; END IF;
 END IF;
 IF p_parent IS NOT NULL THEN
 EXECUTE format('SELECT EXISTS(SELECT 1 FROM public.%I WHERE id=$1 AND is_active)',tbl) INTO parent_ok USING p_parent;
 IF NOT parent_ok THEN RAISE EXCEPTION 'invalid_parent' USING ERRCODE='23514'; END IF;
 EXECUTE format('WITH RECURSIVE ancestors AS (SELECT id,parent_id FROM public.%I WHERE id=$1 UNION SELECT t.id,t.parent_id FROM public.%I t JOIN ancestors a ON t.id=a.parent_id) SELECT EXISTS(SELECT 1 FROM ancestors WHERE id=$2)',tbl,tbl) INTO cycle_found USING p_parent,p_id;
 IF cycle_found THEN RAISE EXCEPTION 'category_cycle' USING ERRCODE='23514'; END IF;
 END IF;
 IF p_id IS NOT NULL AND NOT p_active THEN
 EXECUTE format('SELECT EXISTS(SELECT 1 FROM public.%I WHERE parent_id=$1 AND is_active)',tbl) INTO child_exists USING p_id;
 IF child_exists THEN RAISE EXCEPTION 'active_children' USING ERRCODE='23514'; END IF;
 END IF;
 IF p_id IS NULL THEN
 EXECUTE format('INSERT INTO public.%I AS t(code,name,parent_id,is_active,sort_order) VALUES($1,$2,$3,$4,$5) RETURNING to_jsonb(t)',tbl) INTO new_row USING p_code,btrim(p_name),p_parent,p_active,p_sort;
 ELSE
 EXECUTE format('UPDATE public.%I AS t SET name=$2,parent_id=$3,is_active=$4,sort_order=$5,version=version+1 WHERE id=$1 RETURNING to_jsonb(t)',tbl) INTO new_row USING p_id,btrim(p_name),p_parent,p_active,p_sort;
 END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','master.category.save',tbl,(new_row->>'id')::uuid,jsonb_build_object('before',old_row,'after',new_row,'reason',btrim(p_reason)));
 RETURN new_row;
END $$;
REVOKE ALL ON FUNCTION public.master_category_save(uuid,text,uuid,integer,text,text,uuid,boolean,integer,text) FROM PUBLIC;
CREATE FUNCTION public.master_country_block(p_actor uuid,p_country uuid,p_type text,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE r public.country_restrictions%ROWTYPE;
BEGIN
 PERFORM public.master_owner(p_actor);
 IF p_type IS NULL OR p_type NOT IN ('registration','investment','shipment_origin','shipment_destination','banking','all') OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid restriction' USING ERRCODE='22023'; END IF;
 PERFORM 1 FROM public.countries WHERE id=p_country FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF EXISTS(SELECT 1 FROM public.country_restrictions WHERE country_id=p_country AND restriction_type=p_type AND revoked_at IS NULL AND (effective_to IS NULL OR effective_to>now())) THEN RAISE EXCEPTION 'duplicate restriction' USING ERRCODE='23505'; END IF;
 INSERT INTO public.country_restrictions(country_id,restriction_type,reason,effective_from,created_by) VALUES(p_country,p_type,btrim(p_reason),now(),p_actor) RETURNING * INTO r;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','master.country.block','country_restriction',r.id,to_jsonb(r));
 RETURN to_jsonb(r);
END $$;
REVOKE ALL ON FUNCTION public.master_country_block(uuid,uuid,text,text) FROM PUBLIC;
CREATE FUNCTION public.master_country_revoke(p_actor uuid,p_id uuid,p_version integer,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE r public.country_restrictions%ROWTYPE;
BEGIN
 PERFORM public.master_owner(p_actor);
 IF p_version IS NULL OR p_version<1 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid restriction' USING ERRCODE='22023'; END IF;
 SELECT * INTO r FROM public.country_restrictions WHERE id=p_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 PERFORM 1 FROM public.countries WHERE id=r.country_id FOR UPDATE;
 IF r.version<>p_version OR r.revoked_at IS NOT NULL THEN RAISE EXCEPTION 'stale_version' USING ERRCODE='40001'; END IF;
 UPDATE public.country_restrictions SET revoked_at=now(),revoked_by=p_actor,version=version+1 WHERE id=p_id RETURNING * INTO r;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','master.country.revoke','country_restriction',r.id,jsonb_build_object('reason',btrim(p_reason),'version',r.version));
 RETURN to_jsonb(r);
END $$;
REVOKE ALL ON FUNCTION public.master_country_revoke(uuid,uuid,integer,text) FROM PUBLIC;
CREATE FUNCTION public.master_goods_save(p_actor uuid,p_id uuid,p_version integer,p_name text,p_active boolean,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE old_row public.prohibited_goods%ROWTYPE; r public.prohibited_goods%ROWTYPE;
BEGIN
 PERFORM public.master_owner(p_actor);
 IF length(btrim(coalesce(p_name,''))) NOT BETWEEN 1 AND 200 OR p_active IS NULL OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 OR (p_id IS NULL AND p_version IS NOT NULL) OR (p_id IS NOT NULL AND (p_version IS NULL OR p_version<1)) THEN RAISE EXCEPTION 'invalid goods' USING ERRCODE='22023'; END IF;
 IF p_id IS NULL THEN
 INSERT INTO public.prohibited_goods(name,is_active,reason) VALUES(btrim(p_name),p_active,btrim(p_reason)) RETURNING * INTO r;
 ELSE
 SELECT * INTO old_row FROM public.prohibited_goods WHERE id=p_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF old_row.version<>p_version THEN RAISE EXCEPTION 'stale_version' USING ERRCODE='40001'; END IF;
 UPDATE public.prohibited_goods SET name=btrim(p_name),is_active=p_active,reason=btrim(p_reason),version=version+1,updated_at=now() WHERE id=p_id RETURNING * INTO r;
 END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','master.goods.save','prohibited_goods',r.id,jsonb_build_object('before',CASE WHEN p_id IS NULL THEN NULL ELSE to_jsonb(old_row) END,'after',to_jsonb(r)));
 RETURN to_jsonb(r);
END $$;
REVOKE ALL ON FUNCTION public.master_goods_save(uuid,uuid,integer,text,boolean,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.master_read(uuid,text,integer),public.master_category_save(uuid,text,uuid,integer,text,text,uuid,boolean,integer,text),public.master_country_block(uuid,uuid,text,text),public.master_country_revoke(uuid,uuid,integer,text),public.master_goods_save(uuid,uuid,integer,text,boolean,text) TO shehnat_api_staff_review;
-- Conservative exact normalized text match only; human review of synonyms
-- and classification remains required. Do not alter existing approved trades.
CREATE FUNCTION public.trade_master_policy_guard() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE v public.listing_versions%ROWTYPE;
BEGIN
 IF NEW.status NOT IN ('in_review','approved') OR NEW.status=OLD.status THEN RETURN NEW; END IF;
 SELECT * INTO STRICT v FROM public.listing_versions WHERE listing_id=NEW.id AND revision=NEW.current_revision;
 PERFORM 1 FROM public.product_categories WHERE id=v.category_id AND is_active FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'inactive product category' USING ERRCODE='23514'; END IF;
 PERFORM 1 FROM public.countries WHERE id IN (v.origin_country_id,v.destination_country_id) ORDER BY id FOR SHARE;
 IF EXISTS(SELECT 1 FROM public.country_restrictions c WHERE ((c.country_id=v.origin_country_id AND c.restriction_type IN ('shipment_origin','all')) OR (c.country_id=v.destination_country_id AND c.restriction_type IN ('shipment_destination','all'))) AND c.effective_from<=now() AND (c.effective_to IS NULL OR c.effective_to>now()) AND c.revoked_at IS NULL) THEN RAISE EXCEPTION 'restricted shipment country' USING ERRCODE='23514'; END IF;
 LOCK TABLE public.prohibited_goods IN SHARE MODE;
 IF EXISTS(SELECT 1 FROM public.prohibited_goods g WHERE g.is_active AND (lower(btrim(v.name))=lower(btrim(g.name)) OR EXISTS(SELECT 1 FROM public.shipments sh JOIN public.shipment_items i ON i.shipment_id=sh.id WHERE sh.listing_version_id=v.id AND lower(btrim(i.description))=lower(btrim(g.name))))) THEN RAISE EXCEPTION 'prohibited_goods' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.trade_master_policy_guard() FROM PUBLIC;
CREATE TRIGGER master_policy_listing BEFORE UPDATE OF status ON public.listings FOR EACH ROW EXECUTE FUNCTION public.trade_master_policy_guard();
COMMIT;
