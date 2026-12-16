BEGIN;
-- Read-only owner catalogue. No financial rule, workflow or Step publication.
CREATE FUNCTION public.owner_configuration_catalogue(p_actor uuid,p_kind text,p_offset integer)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE items jsonb;
BEGIN
 PERFORM public.master_owner(p_actor);
 IF p_offset IS NULL OR p_offset NOT BETWEEN 0 AND 100000 THEN RAISE EXCEPTION 'invalid offset' USING ERRCODE='22023'; END IF;
 CASE p_kind
 WHEN 'financial-rules' THEN
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.code,q.revision DESC,q.id),'[]'::jsonb) INTO items
 FROM (SELECT id,code,revision,name,status,calculation_version AS context,effective_from,effective_to
 FROM public.financial_rule_versions ORDER BY code,revision DESC,id OFFSET p_offset LIMIT 101) q;
 WHEN 'approval-workflows' THEN
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.code,q.revision DESC,q.id),'[]'::jsonb) INTO items
 FROM (SELECT w.id,w.code,w.revision,w.name,w.status,w.subject_type AS context,
 NULL::timestamptz AS effective_from,NULL::timestamptz AS effective_to
 FROM public.approval_workflows w ORDER BY w.code,w.revision DESC,w.id OFFSET p_offset LIMIT 101) q;
 WHEN 'step-templates' THEN
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.code,q.revision DESC,q.id),'[]'::jsonb) INTO items
 FROM (SELECT id,code,revision,name,status,NULL::text AS context,
 NULL::timestamptz AS effective_from,NULL::timestamptz AS effective_to
 FROM public.step_templates ORDER BY code,revision DESC,id OFFSET p_offset LIMIT 101) q;
 ELSE RAISE EXCEPTION 'invalid configuration kind' USING ERRCODE='22023';
 END CASE;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(items)>100 THEN items-100 ELSE items END,'hasMore',jsonb_array_length(items)>100);
END $$;
REVOKE ALL ON FUNCTION public.owner_configuration_catalogue(uuid,text,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.owner_configuration_catalogue(uuid,text,integer) TO shehnat_api_staff_review;
COMMIT;
