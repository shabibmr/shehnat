-- CFG-04/06 restricted draft database foundation, migration 181 after 180.
-- Restricted draft read/save only; no publication, retirement or financial activation.
BEGIN;
SET LOCAL search_path=pg_catalog,public,pg_temp;
CREATE TABLE public.configuration_template_draft_receipts (
 actor_id uuid NOT NULL REFERENCES public.users(id),
 request_id uuid NOT NULL,
 command jsonb NOT NULL CHECK(jsonb_typeof(command)='object'),
 result jsonb NOT NULL CHECK(jsonb_typeof(result)='object'),
 created_at timestamptz NOT NULL DEFAULT now(),
 PRIMARY KEY(actor_id,request_id)
);
ALTER TABLE public.configuration_template_draft_receipts ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.configuration_template_draft_receipts FROM PUBLIC,shehnat_api_staff_review;
CREATE TRIGGER configuration_template_receipt_immutable BEFORE UPDATE OR DELETE ON public.configuration_template_draft_receipts FOR EACH ROW EXECUTE FUNCTION public.configuration_evidence_immutable();
CREATE TRIGGER configuration_template_receipt_no_truncate BEFORE TRUNCATE ON public.configuration_template_draft_receipts FOR EACH STATEMENT EXECUTE FUNCTION public.configuration_evidence_immutable();

-- Internal helper: exact persisted snapshot; no actor-facing grant.
CREATE FUNCTION public.configuration_candidate_template_snapshot(p_kind text,p_id uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE snap jsonb;
BEGIN
 IF p_kind='workflow' THEN
  SELECT jsonb_build_object('kind',p_kind,'id',w.id,'code',w.code,'revision',w.revision,'name',w.name,
   'status',w.status,'subjectType',w.subject_type,'items',coalesce((
    SELECT jsonb_agg(jsonb_build_object('sequence',s.sequence_no,'name',s.name,'roleId',s.required_role_id,'permissionId',s.required_permission_id,
     'requiredApprovals',s.required_approvals,'makerChecker',s.maker_checker,'allowOwnerOverride',s.allow_owner_override) ORDER BY s.sequence_no)
    FROM public.approval_workflow_steps s WHERE s.workflow_id=w.id),'[]'::jsonb),'publicationAuthority',false)
   INTO snap FROM public.approval_workflows w WHERE w.id=p_id;
 ELSIF p_kind='step' THEN
  SELECT jsonb_build_object('kind',p_kind,'id',t.id,'code',t.code,'revision',t.revision,'name',t.name,
   'status',t.status,'subjectType',NULL,'items',coalesce((
    SELECT jsonb_agg(jsonb_build_object('sequence',i.sequence_no,'name',i.name,'plannedDurationDays',i.planned_duration_days,
     'stageId',i.stage_id,'verificationRequired',i.verification_required) ORDER BY i.sequence_no)
    FROM public.step_template_items i WHERE i.template_id=t.id),'[]'::jsonb),'publicationAuthority',false)
   INTO snap FROM public.step_templates t WHERE t.id=p_id;
 ELSE RAISE EXCEPTION 'invalid template kind' USING ERRCODE='22023';
 END IF;
 RETURN snap;
END $$;

CREATE FUNCTION public.configuration_candidate_template_read(p_actor uuid,p_kind text,p_id uuid)
RETURNS jsonb LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE snap jsonb;
BEGIN
 PERFORM public.configuration_candidate_owner(p_actor);
 snap:=public.configuration_candidate_template_snapshot(p_kind,p_id);
 IF snap IS NULL THEN RAISE EXCEPTION 'template not found' USING ERRCODE='P0002'; END IF;
 RETURN snap;
END $$;

-- Each save produces a new draft revision: never replace referenced children or
-- modify a published or older draft row. Expected snapshot is an optimistic fence.
-- The existing template tables and constraints remain authoritative.
CREATE FUNCTION public.configuration_candidate_template_save(
 p_actor uuid,p_request uuid,p_kind text,p_code text,p_name text,p_subject text,
 p_expected jsonb,p_items jsonb,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE command jsonb; previous_receipt public.configuration_template_draft_receipts%ROWTYPE;
 current_id uuid; current_revision integer; current_snapshot jsonb; new_id uuid; result jsonb;
 item jsonb; seq bigint; v_role_id uuid; v_permission_id uuid; v_stage_id uuid; approvals integer; days integer;
BEGIN
 PERFORM public.configuration_candidate_owner(p_actor);
 IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION 'configuration commands require read committed' USING ERRCODE='25001'; END IF;
 IF p_request IS NULL OR p_kind IS NULL OR p_kind NOT IN ('workflow','step') OR p_code IS NULL
 OR p_code !~ '^[a-z][a-z0-9_-]{0,79}$' OR length(btrim(coalesce(p_name,''))) NOT BETWEEN 1 AND 150
 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000
 OR jsonb_typeof(p_items) IS DISTINCT FROM 'array' OR (p_expected IS NOT NULL AND jsonb_typeof(p_expected) IS DISTINCT FROM 'object')
 OR (p_kind='workflow' AND length(btrim(coalesce(p_subject,''))) NOT BETWEEN 1 AND 80)
 OR (p_kind='step' AND p_subject IS NOT NULL) THEN RAISE EXCEPTION 'invalid draft command' USING ERRCODE='22023'; END IF;
 IF jsonb_array_length(p_items) NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'invalid draft item count' USING ERRCODE='22023'; END IF;
 command:=jsonb_build_object('kind',p_kind,'code',p_code,'name',btrim(p_name),'subjectType',p_subject,
  'expected',p_expected,'items',p_items,'reason',btrim(p_reason));
 PERFORM pg_advisory_xact_lock(hashtextextended('configuration-template:'||p_actor::text||':'||p_request::text,0));
 SELECT * INTO previous_receipt FROM public.configuration_template_draft_receipts q WHERE q.actor_id=p_actor AND q.request_id=p_request;
 IF FOUND THEN
  IF previous_receipt.command IS DISTINCT FROM command THEN RAISE EXCEPTION 'template request conflict' USING ERRCODE='23505'; END IF;
  RETURN previous_receipt.result;
 END IF;
 -- Serialize with direct domain template writers, not just this candidate.
 IF p_kind='workflow' THEN
  LOCK TABLE public.approval_workflows,public.approval_workflow_steps IN SHARE ROW EXCLUSIVE MODE;
  SELECT w.id,w.revision INTO current_id,current_revision FROM public.approval_workflows w WHERE w.code=p_code ORDER BY w.revision DESC LIMIT 1;
 ELSE
  LOCK TABLE public.step_templates,public.step_template_items IN SHARE ROW EXCLUSIVE MODE;
  SELECT t.id,t.revision INTO current_id,current_revision FROM public.step_templates t WHERE t.code=p_code ORDER BY t.revision DESC LIMIT 1;
 END IF;
 IF current_id IS NOT NULL THEN
  current_snapshot:=public.configuration_candidate_template_snapshot(p_kind,current_id);
  IF current_snapshot IS DISTINCT FROM p_expected OR (p_kind='workflow' AND current_snapshot->>'subjectType' IS DISTINCT FROM p_subject) THEN
   RAISE EXCEPTION 'stale template snapshot' USING ERRCODE='40001';
  END IF;
  IF current_snapshot->>'name'=btrim(p_name) AND current_snapshot->'items'=p_items THEN RAISE EXCEPTION 'draft has no change' USING ERRCODE='22023'; END IF;
 ELSIF p_expected IS NOT NULL THEN RAISE EXCEPTION 'stale template snapshot' USING ERRCODE='40001';
 END IF;
 IF current_revision=2147483647 THEN RAISE EXCEPTION 'template revision exhausted' USING ERRCODE='22023'; END IF;
 IF p_kind='workflow' THEN
  INSERT INTO public.approval_workflows(code,revision,name,subject_type,created_by)
  VALUES(p_code,coalesce(current_revision,0)+1,btrim(p_name),p_subject,p_actor) RETURNING id INTO new_id;
 ELSE
  INSERT INTO public.step_templates(code,revision,name)
  VALUES(p_code,coalesce(current_revision,0)+1,btrim(p_name)) RETURNING id INTO new_id;
 END IF;
 FOR item,seq IN SELECT e.value,e.ordinality FROM jsonb_array_elements(p_items) WITH ORDINALITY e(value,ordinality) LOOP
  IF jsonb_typeof(item) IS DISTINCT FROM 'object' OR jsonb_typeof(item->'sequence') IS DISTINCT FROM 'number'
   OR item->>'sequence' IS DISTINCT FROM seq::text OR jsonb_typeof(item->'name') IS DISTINCT FROM 'string'
   OR length(btrim(item->>'name')) NOT BETWEEN 1 AND 150 THEN RAISE EXCEPTION 'invalid ordered item' USING ERRCODE='22023'; END IF;
  IF p_kind='workflow' THEN
   IF NOT (item ?& ARRAY['sequence','name','roleId','permissionId','requiredApprovals','makerChecker','allowOwnerOverride'])
   OR EXISTS(SELECT 1 FROM jsonb_object_keys(item) k(key) WHERE k.key NOT IN ('sequence','name','roleId','permissionId','requiredApprovals','makerChecker','allowOwnerOverride'))
   OR jsonb_typeof(item->'roleId') IS DISTINCT FROM 'string' OR jsonb_typeof(item->'permissionId') IS DISTINCT FROM 'string'
   OR jsonb_typeof(item->'requiredApprovals') IS DISTINCT FROM 'number' OR coalesce(item->>'requiredApprovals','') !~ '^[1-9][0-9]?$'
   OR item->'makerChecker' IS DISTINCT FROM 'true'::jsonb OR jsonb_typeof(item->'allowOwnerOverride') IS DISTINCT FROM 'boolean'
   THEN RAISE EXCEPTION 'invalid workflow stage' USING ERRCODE='22023'; END IF;
   v_role_id:=(item->>'roleId')::uuid; v_permission_id:=(item->>'permissionId')::uuid; approvals:=(item->>'requiredApprovals')::integer;
   IF approvals NOT BETWEEN 1 AND 20 THEN RAISE EXCEPTION 'invalid approval count' USING ERRCODE='22023'; END IF;
   PERFORM 1 FROM public.roles r JOIN public.role_permissions rp ON rp.role_id=r.id JOIN public.permissions pm ON pm.id=rp.permission_id
    WHERE r.id=v_role_id AND r.is_active AND pm.id=v_permission_id FOR SHARE OF r,rp,pm;
   IF NOT FOUND THEN RAISE EXCEPTION 'inactive or incompatible role permission' USING ERRCODE='22023'; END IF;
   INSERT INTO public.approval_workflow_steps(workflow_id,sequence_no,name,required_role_id,required_permission_id,required_approvals,maker_checker,allow_owner_override)
   VALUES(new_id,seq::integer,btrim(item->>'name'),v_role_id,v_permission_id,approvals,true,(item->>'allowOwnerOverride')::boolean);
  ELSE
   IF NOT (item ?& ARRAY['sequence','name','plannedDurationDays','stageId','verificationRequired'])
   OR EXISTS(SELECT 1 FROM jsonb_object_keys(item) k(key) WHERE k.key NOT IN ('sequence','name','plannedDurationDays','stageId','verificationRequired'))
   OR jsonb_typeof(item->'plannedDurationDays') IS DISTINCT FROM 'number' OR coalesce(item->>'plannedDurationDays','') !~ '^(0|[1-9][0-9]{0,9})$'
   OR (item->'stageId'<>'null'::jsonb AND jsonb_typeof(item->'stageId') IS DISTINCT FROM 'string')
   OR jsonb_typeof(item->'verificationRequired') IS DISTINCT FROM 'boolean'
   THEN RAISE EXCEPTION 'invalid Step item' USING ERRCODE='22023'; END IF;
   IF (item->>'plannedDurationDays')::bigint>2147483647 THEN RAISE EXCEPTION 'invalid duration' USING ERRCODE='22023'; END IF;
   days:=(item->>'plannedDurationDays')::integer; v_stage_id:=(item->>'stageId')::uuid;
   IF v_stage_id IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.shipment_stages s WHERE s.id=v_stage_id AND s.stage_no BETWEEN 1 AND 5)
    THEN RAISE EXCEPTION 'invalid shipment stage' USING ERRCODE='22023'; END IF;
   INSERT INTO public.step_template_items(template_id,sequence_no,name,planned_duration_days,stage_id,verification_required)
   VALUES(new_id,seq::integer,btrim(item->>'name'),days,v_stage_id,(item->>'verificationRequired')::boolean);
  END IF;
 END LOOP;
 result:=public.configuration_candidate_template_snapshot(p_kind,new_id);
 IF result IS NULL OR result->>'status'<>'draft' THEN RAISE EXCEPTION 'draft snapshot unavailable' USING ERRCODE='55000'; END IF;
 INSERT INTO public.configuration_template_draft_receipts(actor_id,request_id,command,result) VALUES(p_actor,p_request,command,result);
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
 VALUES(p_actor,'user','configuration.template.draft','configuration_template',new_id,jsonb_build_object('before',current_snapshot,'after',result,'reason',btrim(p_reason)));
 RETURN result;
END $$;
REVOKE ALL ON FUNCTION public.configuration_candidate_template_snapshot(text,uuid),
 public.configuration_candidate_template_read(uuid,text,uuid),
 public.configuration_candidate_template_save(uuid,uuid,text,text,text,text,jsonb,jsonb,text) FROM PUBLIC,shehnat_api_staff_review;
-- Existing owner/settings.manage guard runs inside both restricted commands.
ALTER FUNCTION public.configuration_candidate_template_read(uuid,text,uuid) SECURITY DEFINER;
ALTER FUNCTION public.configuration_candidate_template_save(uuid,uuid,text,text,text,text,jsonb,jsonb,text) SECURITY DEFINER;
GRANT EXECUTE ON FUNCTION public.configuration_candidate_template_read(uuid,text,uuid),
 public.configuration_candidate_template_save(uuid,uuid,text,text,text,text,jsonb,jsonb,text) TO shehnat_api_staff_review;
-- Bounded editor lookup; actual save still checks current roles and Stage IDs.
CREATE FUNCTION public.configuration_candidate_template_options(p_actor uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pairs jsonb; stages jsonb; subjects jsonb;
BEGIN
 PERFORM public.configuration_candidate_owner(p_actor);
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q."roleName",q."permissionName",q."roleId",q."permissionId"),'[]'::jsonb) INTO pairs
 FROM (SELECT r.id AS "roleId",r.name AS "roleName",p.id AS "permissionId",p.name AS "permissionName"
 FROM public.roles r JOIN public.role_permissions rp ON rp.role_id=r.id JOIN public.permissions p ON p.id=rp.permission_id
 WHERE r.is_active ORDER BY r.name,p.name,r.id,p.id LIMIT 5001) q;
 SELECT coalesce(jsonb_agg(jsonb_build_object('id',s.id,'number',s.stage_no,'name',s.name) ORDER BY s.stage_no),'[]'::jsonb) INTO stages
 FROM public.shipment_stages s WHERE s.stage_no BETWEEN 1 AND 5;
 SELECT coalesce(jsonb_agg(q.subject_type ORDER BY q.subject_type),'[]'::jsonb) INTO subjects FROM
 (SELECT DISTINCT subject_type FROM public.approval_workflows ORDER BY subject_type LIMIT 101) q;
 IF jsonb_array_length(pairs)>5000 OR jsonb_array_length(stages)>5 OR jsonb_array_length(subjects)>100 THEN
  RAISE EXCEPTION 'configuration editor options exceed bounds' USING ERRCODE='55000';
 END IF;
 RETURN jsonb_build_object('rolePermissions',pairs,'stages',stages,'subjects',subjects,'publicationAuthority',false);
END $$;
REVOKE ALL ON FUNCTION public.configuration_candidate_template_options(uuid) FROM PUBLIC,shehnat_api_staff_review;
GRANT EXECUTE ON FUNCTION public.configuration_candidate_template_options(uuid) TO shehnat_api_staff_review;

-- Read-only actor-scoped reconciliation of the exact immutable command.
CREATE FUNCTION public.configuration_candidate_template_outcome(p_actor uuid,p_request uuid,p_kind text,p_code text,p_name text,p_subject text,p_expected jsonb,p_items jsonb,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE recorded public.configuration_template_draft_receipts%ROWTYPE; command jsonb;
BEGIN
 PERFORM public.configuration_candidate_owner(p_actor);
 IF p_request IS NULL OR p_kind IS NULL OR p_kind NOT IN ('workflow','step') OR p_code IS NULL
 OR p_code !~ '^[a-z][a-z0-9_-]{0,79}$' OR length(btrim(coalesce(p_name,''))) NOT BETWEEN 1 AND 150
 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 OR jsonb_typeof(p_items) IS DISTINCT FROM 'array'
 OR (p_expected IS NOT NULL AND jsonb_typeof(p_expected) IS DISTINCT FROM 'object')
 OR (p_kind='workflow' AND length(btrim(coalesce(p_subject,''))) NOT BETWEEN 1 AND 80)
 OR (p_kind='step' AND p_subject IS NOT NULL) THEN RAISE EXCEPTION 'invalid template outcome query' USING ERRCODE='22023'; END IF;
 IF jsonb_array_length(p_items) NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'invalid draft item count' USING ERRCODE='22023'; END IF;
 command:=jsonb_build_object('kind',p_kind,'code',p_code,'name',btrim(p_name),'subjectType',p_subject,'expected',p_expected,'items',p_items,'reason',btrim(p_reason));
 SELECT * INTO recorded FROM public.configuration_template_draft_receipts q WHERE q.actor_id=p_actor AND q.request_id=p_request;
 IF NOT FOUND THEN RETURN jsonb_build_object('state','not_observed','receipt',NULL,'publicationAuthority',false); END IF;
 IF recorded.command IS DISTINCT FROM command THEN RAISE EXCEPTION 'template request conflict' USING ERRCODE='23505'; END IF;
 RETURN jsonb_build_object('state','recorded','receipt',recorded.result,'publicationAuthority',false);
END $$;
REVOKE ALL ON FUNCTION public.configuration_candidate_template_outcome(uuid,uuid,text,text,text,text,jsonb,jsonb,text) FROM PUBLIC,shehnat_api_staff_review;
GRANT EXECUTE ON FUNCTION public.configuration_candidate_template_outcome(uuid,uuid,text,text,text,text,jsonb,jsonb,text) TO shehnat_api_staff_review;
COMMIT;
