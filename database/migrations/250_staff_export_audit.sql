BEGIN;
-- Every PDF or Excel file that staff export from Admin is recorded before the
-- file is saved. The file holds only what the same staff member could already
-- read; this records that it left the system. 243-249 are left for work in progress elsewhere.
CREATE FUNCTION public.staff_record_export(p_actor uuid,p_report text,p_format text,p_rows integer,p_entity uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE export_id uuid; export_time timestamptz:=statement_timestamp();
BEGIN
 PERFORM 1 FROM public.users WHERE id=p_actor AND account_type='staff' AND status='active' FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'staff_required' USING ERRCODE='42501'; END IF;
 IF p_report IS NULL OR p_report !~ '^[a-z]+(-[a-z]+)*$' OR length(p_report)>60
  OR p_format IS NULL OR p_format NOT IN ('pdf','xlsx') OR p_rows IS NULL OR p_rows NOT BETWEEN 0 AND 10000
 THEN RAISE EXCEPTION 'invalid export' USING ERRCODE='22023'; END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
 VALUES(p_actor,'user','report.export','report',p_entity,jsonb_build_object('report',p_report,'format',p_format,'rows',p_rows))
 RETURNING id INTO export_id;
 RETURN jsonb_build_object('exportId',export_id,'exportedAt',export_time);
END $$;
REVOKE ALL ON FUNCTION public.staff_record_export(uuid,text,text,integer,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_record_export(uuid,text,text,integer,uuid) TO shehnat_api_staff_review;
COMMIT;
