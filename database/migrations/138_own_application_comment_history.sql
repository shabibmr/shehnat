BEGIN;
-- Provisional 102; participant history only, no internal notes or staff identity.
CREATE FUNCTION public.list_own_application_comments(p_actor uuid,p_application uuid,p_before uuid,p_limit integer) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE items jsonb; next_id uuid;
BEGIN
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 50 OR p_application IS NULL THEN RAISE EXCEPTION 'invalid page' USING ERRCODE='22023'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.parties p ON p.user_id=u.id JOIN public.applications a ON a.party_id=p.id WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer' AND a.id=p_application) THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT coalesce(jsonb_agg(jsonb_build_object('id',q.id,'body',q.body,'visibility','participant','authoredByMe',q.author_id=p_actor,'createdAt',q.created_at) ORDER BY q.id DESC),'[]'::jsonb) INTO items
 FROM (SELECT c.id,c.body,c.author_id,c.created_at FROM public.comments c WHERE c.application_id=p_application AND c.visibility='participant' AND (p_before IS NULL OR c.id<p_before) ORDER BY c.id DESC LIMIT p_limit+1) q;
 IF jsonb_array_length(items)>p_limit THEN items:=items-p_limit;next_id:=(items->(p_limit-1)->>'id')::uuid; END IF;
 RETURN jsonb_build_object('items',items,'nextBefore',next_id);
END $$;
REVOKE ALL ON FUNCTION public.list_own_application_comments(uuid,uuid,uuid,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.list_own_application_comments(uuid,uuid,uuid,integer) TO shehnat_api_onboarding;
COMMIT;
