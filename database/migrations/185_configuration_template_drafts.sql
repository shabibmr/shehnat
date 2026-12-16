BEGIN;
-- CFG-04/06 restricted draft database foundation, owner-approved candidate migration 185 after 184.
-- Restricted draft read/save only; no publication, retirement or financial activation.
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

-- Publication lifecycle candidate for disposable verification ONLY.
-- No application capability is granted until reviewer/publication policy is approved.
CREATE TABLE public.configuration_template_publications (
 actor_id uuid NOT NULL REFERENCES public.users(id) ON DELETE RESTRICT,
 request_id uuid NOT NULL,
 kind text NOT NULL CHECK(kind IN ('workflow','step')),
 template_id uuid NOT NULL,
 maker_id uuid NOT NULL REFERENCES public.users(id) ON DELETE RESTRICT,
 command jsonb NOT NULL CHECK(jsonb_typeof(command)='object'),
 result jsonb NOT NULL CHECK(jsonb_typeof(result)='object'),
 created_at timestamptz NOT NULL DEFAULT now(),
 PRIMARY KEY(actor_id,request_id), UNIQUE(kind,template_id), CHECK(actor_id<>maker_id)
);
ALTER TABLE public.configuration_template_publications ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.configuration_template_publications FROM PUBLIC,shehnat_api_staff_review;
CREATE TRIGGER configuration_template_publication_immutable BEFORE UPDATE OR DELETE ON public.configuration_template_publications FOR EACH ROW EXECUTE FUNCTION public.configuration_evidence_immutable();
CREATE TRIGGER configuration_template_publication_no_truncate BEFORE TRUNCATE ON public.configuration_template_publications FOR EACH STATEMENT EXECUTE FUNCTION public.configuration_evidence_immutable();

CREATE FUNCTION public.configuration_candidate_template_publish(
 p_actor uuid,p_request uuid,p_kind text,p_id uuid,p_expected jsonb,p_previous jsonb,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE d jsonb; prev jsonb; published jsonb; cmd jsonb; result jsonb;
 prior public.configuration_template_publications%ROWTYPE;
 maker uuid; maker_count bigint; previous_id uuid; latest_id uuid; v_code text;
BEGIN
 -- Synthetic two-owner candidate; not an approved production authority mapping.
 PERFORM public.configuration_candidate_owner(p_actor);
 IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION 'configuration commands require read committed' USING ERRCODE='25001'; END IF;
 IF p_request IS NULL OR p_id IS NULL OR p_kind IS NULL OR p_kind NOT IN ('workflow','step')
 OR jsonb_typeof(p_expected) IS DISTINCT FROM 'object'
 OR (p_previous IS NOT NULL AND jsonb_typeof(p_previous) IS DISTINCT FROM 'object')
 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid publication command' USING ERRCODE='22023'; END IF;
 cmd:=jsonb_build_object('kind',p_kind,'id',p_id,'expected',p_expected,'previous',p_previous,'reason',btrim(p_reason));
 PERFORM pg_advisory_xact_lock(hashtextextended('configuration-template-publish:'||p_actor::text||':'||p_request::text,0));
 SELECT * INTO prior FROM public.configuration_template_publications x WHERE x.actor_id=p_actor AND x.request_id=p_request;
 IF FOUND THEN
  IF prior.command IS DISTINCT FROM cmd THEN RAISE EXCEPTION 'publication request conflict' USING ERRCODE='23505'; END IF;
  RETURN prior.result;
 END IF;
 IF p_kind='workflow' THEN LOCK TABLE public.approval_workflows,public.approval_workflow_steps IN SHARE ROW EXCLUSIVE MODE;
 ELSE LOCK TABLE public.step_templates,public.step_template_items IN SHARE ROW EXCLUSIVE MODE; END IF;
 d:=public.configuration_candidate_template_snapshot(p_kind,p_id);
 IF d IS NULL OR d->>'status'<>'draft' OR d IS DISTINCT FROM p_expected THEN RAISE EXCEPTION 'stale publication draft' USING ERRCODE='40001'; END IF;
 -- Only a draft created by our immutable recorded command may be published.
 SELECT count(*) INTO maker_count FROM public.configuration_template_draft_receipts x WHERE x.result=d;
 IF maker_count<>1 THEN RAISE EXCEPTION 'unbound publication draft' USING ERRCODE='40001'; END IF;
 SELECT x.actor_id INTO maker FROM public.configuration_template_draft_receipts x WHERE x.result=d;
 IF maker=p_actor THEN RAISE EXCEPTION 'maker cannot publish own draft' USING ERRCODE='42501'; END IF;
 v_code:=d->>'code';
 IF jsonb_array_length(d->'items') NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'invalid publication item count' USING ERRCODE='22023'; END IF;
 IF p_kind='workflow' THEN
  SELECT w.id INTO latest_id FROM public.approval_workflows w WHERE w.code=v_code ORDER BY w.revision DESC LIMIT 1;
  SELECT w.id INTO previous_id FROM public.approval_workflows w WHERE w.code=v_code AND w.status='published';
  -- A second published code for the same subject could change consumer routing.
  IF EXISTS(SELECT 1 FROM public.approval_workflows w WHERE w.status='published' AND w.subject_type=d->>'subjectType' AND w.code<>v_code) THEN
   RAISE EXCEPTION 'ambiguous published workflow subject' USING ERRCODE='40001';
  END IF;
  LOCK TABLE public.roles,public.role_permissions,public.permissions IN SHARE MODE;
  IF EXISTS(SELECT 1 FROM public.approval_workflow_steps s WHERE s.workflow_id=p_id AND (NOT s.maker_checker OR NOT EXISTS(
    SELECT 1 FROM public.roles r JOIN public.role_permissions rp ON rp.role_id=r.id WHERE r.id=s.required_role_id AND r.is_active AND rp.permission_id=s.required_permission_id))) THEN
   RAISE EXCEPTION 'invalid current workflow authority' USING ERRCODE='22023';
  END IF;
 ELSE
  SELECT t.id INTO latest_id FROM public.step_templates t WHERE t.code=v_code ORDER BY t.revision DESC LIMIT 1;
  SELECT t.id INTO previous_id FROM public.step_templates t WHERE t.code=v_code AND t.status='published';
  IF EXISTS(SELECT 1 FROM public.step_template_items i WHERE i.template_id=p_id AND i.stage_id IS NOT NULL AND NOT EXISTS(
   SELECT 1 FROM public.shipment_stages s WHERE s.id=i.stage_id AND s.stage_no BETWEEN 1 AND 5)) THEN RAISE EXCEPTION 'invalid publication Stage' USING ERRCODE='22023'; END IF;
 END IF;
 IF latest_id IS DISTINCT FROM p_id THEN RAISE EXCEPTION 'newer template revision exists' USING ERRCODE='40001'; END IF;
 IF previous_id IS NOT NULL THEN prev:=public.configuration_candidate_template_snapshot(p_kind,previous_id); END IF;
 IF prev IS DISTINCT FROM p_previous THEN RAISE EXCEPTION 'stale published predecessor' USING ERRCODE='40001'; END IF;
 -- Existing requests/shipments keep their version IDs; never rewrite child rows.
 IF p_kind='workflow' THEN
  IF previous_id IS NOT NULL THEN UPDATE public.approval_workflows SET status='retired' WHERE id=previous_id; END IF;
  UPDATE public.approval_workflows SET status='published',published_at=statement_timestamp() WHERE id=p_id;
 ELSE
  IF previous_id IS NOT NULL THEN UPDATE public.step_templates SET status='retired' WHERE id=previous_id; END IF;
  UPDATE public.step_templates SET status='published' WHERE id=p_id;
 END IF;
 published:=public.configuration_candidate_template_snapshot(p_kind,p_id);
 IF published IS DISTINCT FROM jsonb_set(d,'{status}','"published"'::jsonb) THEN RAISE EXCEPTION 'publication snapshot mismatch' USING ERRCODE='55000'; END IF;
 IF previous_id IS NOT NULL AND public.configuration_candidate_template_snapshot(p_kind,previous_id) IS DISTINCT FROM jsonb_set(prev,'{status}','"retired"'::jsonb) THEN
  RAISE EXCEPTION 'retirement snapshot mismatch' USING ERRCODE='55000'; END IF;
 result:=jsonb_build_object('makerId',maker,'reviewerId',p_actor,'before',d,'published',published,'previous',prev,
  'retired',CASE WHEN previous_id IS NULL THEN NULL ELSE public.configuration_candidate_template_snapshot(p_kind,previous_id) END,'executionAuthority',false);
 INSERT INTO public.configuration_template_publications(actor_id,request_id,kind,template_id,maker_id,command,result)
 VALUES(p_actor,p_request,p_kind,p_id,maker,cmd,result);
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
 VALUES(p_actor,'user','configuration.template.publish','configuration_template',p_id,result||jsonb_build_object('reason',btrim(p_reason)));
 RETURN result;
END $$;
REVOKE ALL ON FUNCTION public.configuration_candidate_template_publish(uuid,uuid,text,uuid,jsonb,jsonb,text) FROM PUBLIC,shehnat_api_staff_review;
-- No SECURITY DEFINER, no GRANT, no application route.
-- Replace only the existing authorized listing-plan command from 031.
-- CREATE OR REPLACE preserves its established ACL and actor checks. No template
-- publication authority, table privileges or additional runtime role is granted.
CREATE OR REPLACE FUNCTION public.trade_save_listing_plan(p_actor uuid,p_listing uuid,p_plan jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pid uuid; l public.listings%ROWTYPE; v uuid; sid uuid; stid uuid; stageid uuid; rev integer; sh jsonb; st jsonb; item jsonb; doc jsonb; req jsonb; i integer:=0; j integer; duration integer; cycle integer:=0; target bigint:=0; sale bigint:=0; minval bigint; tags integer[]; origin uuid; dest uuid; buyer uuid; cat uuid; ruleid uuid; totals record; pin_id uuid; pin record; previous_pin public.shipment_steps%ROWTYPE;
BEGIN
 SELECT p.id INTO pid FROM public.parties p JOIN public.users u ON u.id=p.user_id JOIN public.manager_profiles m ON m.party_id=p.id JOIN public.party_roles pr ON pr.party_id=p.id AND pr.role_code='manager' AND pr.status='active'
 WHERE u.id=p_actor AND u.account_type='customer' AND u.status='active' AND p.status='active' AND p.kyc_status='approved'
 AND EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id AND r.is_active JOIN public.role_permissions rp ON rp.role_id=r.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=u.id AND ur.revoked_at IS NULL AND pm.code='listing.create')
 AND NOT EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('listing_block','account_suspension') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL)
 FOR UPDATE OF p;
 IF NOT FOUND THEN RAISE EXCEPTION 'manager_required' USING ERRCODE='42501'; END IF;

 SELECT * INTO l FROM public.listings WHERE id=p_listing AND manager_party_id=pid FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF jsonb_typeof(p_plan) IS DISTINCT FROM 'object' OR octet_length(p_plan::text)>1048576 OR coalesce(p_plan->>'version','') !~ '^[0-9]{1,10}$' THEN RAISE EXCEPTION 'invalid_plan' USING ERRCODE='22023'; END IF;
 IF l.status<>'draft' OR l.version IS DISTINCT FROM (p_plan->>'version')::bigint THEN RAISE EXCEPTION 'stale_draft' USING ERRCODE='40001'; END IF;
 IF coalesce(length(btrim(p_plan->>'name')),0) NOT BETWEEN 1 AND 200 OR coalesce(length(btrim(p_plan->>'buyerName')),0) NOT BETWEEN 1 AND 200 OR coalesce(p_plan->>'managerCapitalPct','') !~ '^[0-9]{1,2}$' OR coalesce(p_plan->>'investorProfitPct','') !~ '^[0-9]{1,2}$' OR coalesce(p_plan->>'minimumInvestmentCents','') !~ '^(0|[1-9][0-9]{0,11})$' THEN RAISE EXCEPTION 'invalid_plan' USING ERRCODE='22023'; END IF;
 origin:=(p_plan->>'originCountryId')::uuid; dest:=(p_plan->>'destinationCountryId')::uuid; buyer:=(p_plan->>'buyerCountryId')::uuid; cat:=(p_plan->>'categoryId')::uuid; ruleid:=(p_plan->>'financialRuleVersionId')::uuid;
 IF origin=dest THEN RAISE EXCEPTION 'same_country' USING ERRCODE='23514'; END IF;
 IF EXISTS(SELECT 1 FROM unnest(ARRAY[origin,dest,buyer]) x(id) WHERE NOT EXISTS(SELECT 1 FROM public.countries c WHERE c.id=x.id AND c.is_active)) THEN RAISE EXCEPTION 'invalid_country' USING ERRCODE='23514'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.product_categories WHERE id=cat AND is_active) THEN RAISE EXCEPTION 'invalid_category' USING ERRCODE='23514'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.financial_rule_versions WHERE id=ruleid AND code='listing_settlement' AND status IN ('draft','approved')) THEN RAISE EXCEPTION 'invalid_rule' USING ERRCODE='23514'; END IF;
 IF jsonb_typeof(p_plan->'shipments') IS DISTINCT FROM 'array' OR jsonb_typeof(p_plan->'documentVersionIds') IS DISTINCT FROM 'array' THEN RAISE EXCEPTION 'invalid_plan' USING ERRCODE='22023'; END IF;
 IF jsonb_array_length(p_plan->'shipments') NOT BETWEEN 1 AND 20 OR jsonb_array_length(p_plan->'documentVersionIds')>20 THEN RAISE EXCEPTION 'invalid_plan' USING ERRCODE='22023'; END IF;
 FOR sh IN SELECT value FROM jsonb_array_elements(p_plan->'shipments') LOOP
 IF coalesce(length(btrim(sh->>'name')),0) NOT BETWEEN 1 AND 200 OR length(sh->>'containerDescription')>200 OR coalesce(sh->>'startDays','') !~ '^[0-9]{1,3}$' OR coalesce(sh->>'goodsCostCents','') !~ '^[1-9][0-9]{0,11}$' OR coalesce(sh->>'saleCents','') !~ '^[1-9][0-9]{0,11}$' OR jsonb_typeof(sh->'items') IS DISTINCT FROM 'array' OR jsonb_typeof(sh->'steps') IS DISTINCT FROM 'array' THEN RAISE EXCEPTION 'invalid_shipment_amount' USING ERRCODE='22023'; END IF;
 IF jsonb_array_length(sh->'items') NOT BETWEEN 1 AND 100 OR jsonb_array_length(sh->'steps') NOT BETWEEN 5 AND 100 OR (sh->>'startDays')::integer>365 THEN RAISE EXCEPTION 'invalid_plan' USING ERRCODE='22023'; END IF;
 target:=target+(sh->>'goodsCostCents')::bigint; sale:=sale+(sh->>'saleCents')::bigint; duration:=(sh->>'startDays')::integer; tags:=ARRAY[]::integer[];
 FOR item IN SELECT value FROM jsonb_array_elements(sh->'items') LOOP
 IF coalesce(length(btrim(item->>'description')),0) NOT BETWEEN 1 AND 300 OR coalesce(length(btrim(item->>'unit')),0) NOT BETWEEN 1 AND 40 OR coalesce(item->>'quantity','') !~ '^[0-9]{1,12}([.][0-9]{1,6})?$' THEN RAISE EXCEPTION 'invalid_plan' USING ERRCODE='22023'; END IF;
 IF (item->>'quantity')::numeric<=0 THEN RAISE EXCEPTION 'invalid_shipment_amount' USING ERRCODE='23514'; END IF;
 END LOOP;
 FOR st IN SELECT value FROM jsonb_array_elements(sh->'steps') LOOP
 IF coalesce(length(btrim(st->>'name')),0) NOT BETWEEN 1 AND 200 OR coalesce(st->>'ownerKind','') NOT IN ('manager','operations') OR coalesce(st->>'durationDays','') !~ '^[0-9]{1,3}$' OR coalesce(st->>'costCents','') !~ '^(0|[1-9][0-9]{0,11})$' OR jsonb_typeof(st->'verificationRequired') IS DISTINCT FROM 'boolean' OR jsonb_typeof(st->'requiredDocuments') IS DISTINCT FROM 'array' THEN RAISE EXCEPTION 'invalid_plan' USING ERRCODE='22023'; END IF;
 IF (st->>'durationDays')::integer>365 OR jsonb_array_length(st->'requiredDocuments')>20 THEN RAISE EXCEPTION 'invalid_plan' USING ERRCODE='22023'; END IF;
 IF st ? 'stageNo' THEN
 IF coalesce(st->>'stageNo','') !~ '^[1-5]$' THEN RAISE EXCEPTION 'missing_stage_tags' USING ERRCODE='23514'; END IF;
 tags:=array_append(tags,(st->>'stageNo')::integer);
 END IF;
 FOR req IN SELECT value FROM jsonb_array_elements(st->'requiredDocuments') LOOP
 IF jsonb_typeof(req) IS DISTINCT FROM 'string' OR length(btrim(req#>>'{}')) NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'invalid_plan' USING ERRCODE='22023'; END IF;
 END LOOP;
 target:=target+(st->>'costCents')::bigint; duration:=duration+(st->>'durationDays')::integer;
 END LOOP;
 IF NOT tags @> ARRAY[1,2,3,4,5] THEN RAISE EXCEPTION 'missing_stage_tags' USING ERRCODE='23514'; END IF;
 cycle:=greatest(cycle,duration);
 END LOOP;
 minval:=(p_plan->>'minimumInvestmentCents')::bigint;
 IF target NOT BETWEEN 100000 AND 1000000000 OR minval NOT BETWEEN 1 AND target OR cycle NOT BETWEEN 1 AND 365 THEN RAISE EXCEPTION 'invalid_plan_totals' USING ERRCODE='23514'; END IF;
 FOR doc IN SELECT value FROM jsonb_array_elements(p_plan->'documentVersionIds') LOOP
 PERFORM dv.id FROM public.document_versions dv JOIN public.documents d ON d.id=dv.document_id WHERE dv.id=(doc#>>'{}')::uuid AND d.owner_party_id=pid AND d.document_type='listing_evidence' AND d.status='active' AND dv.scan_status='clean' FOR SHARE OF dv,d;
 IF NOT FOUND THEN RAISE EXCEPTION 'invalid_evidence' USING ERRCODE='23514'; END IF;
 END LOOP;
 -- Existing pinned Steps cannot silently lose or switch their template identity.
 -- The current write contract preserves the recorded shipment/Step positions.
 IF EXISTS(SELECT 1 FROM public.listing_versions lv JOIN public.shipments old_sh ON old_sh.listing_version_id=lv.id
 JOIN public.shipment_steps old_st ON old_st.shipment_id=old_sh.id
 WHERE lv.listing_id=l.id AND lv.revision=l.current_revision AND old_st.template_item_id IS NOT NULL
 AND lower(p_plan #>> ARRAY['shipments',(old_sh.shipment_number-1)::text,'steps',(old_st.sequence_no-1)::text,'templateItemId']) IS DISTINCT FROM old_st.template_item_id::text)
 THEN RAISE EXCEPTION 'template_pin_changed' USING ERRCODE='23514'; END IF;
 rev:=l.current_revision+1;
 INSERT INTO public.listing_versions(listing_id,revision,name,category_id,origin_country_id,destination_country_id,manager_capital_pct,investor_profit_pct,minimum_investment_cents,funding_target_cents,expected_sale_cents,cycle_days,financial_rule_version_id,terms_snapshot,created_by) VALUES(l.id,rev,p_plan->>'name',cat,origin,dest,(p_plan->>'managerCapitalPct')::integer,(p_plan->>'investorProfitPct')::integer,minval,target,sale,cycle,ruleid,'{"source":"manager_draft","planVersion":1}',p_actor) RETURNING id INTO v;
 UPDATE public.listings SET current_revision=rev,version=version+1 WHERE id=l.id;
 INSERT INTO public.listing_parties(listing_version_id,role_code,party_id) VALUES(v,'manager',pid);
 INSERT INTO public.listing_parties(listing_version_id,role_code,counterparty_name,country_id) VALUES(v,'buyer',p_plan->>'buyerName',buyer);
 FOR sh IN SELECT value FROM jsonb_array_elements(p_plan->'shipments') LOOP
 i:=i+1; j:=0;
 INSERT INTO public.shipments(listing_version_id,shipment_number,name,planned_start_days,expected_goods_cost_cents,expected_sale_cents,container_description) VALUES(v,i,sh->>'name',(sh->>'startDays')::integer,(sh->>'goodsCostCents')::bigint,(sh->>'saleCents')::bigint,sh->>'containerDescription') RETURNING id INTO sid;
 FOR item IN SELECT value FROM jsonb_array_elements(sh->'items') LOOP
 INSERT INTO public.shipment_items(shipment_id,description,quantity,unit) VALUES(sid,item->>'description',(item->>'quantity')::numeric,item->>'unit');
 END LOOP;
 FOR st IN SELECT value FROM jsonb_array_elements(sh->'steps') LOOP
 j:=j+1; stageid:=NULL;
 IF st ? 'stageNo' THEN SELECT id INTO STRICT stageid FROM public.shipment_stages WHERE stage_no=(st->>'stageNo')::integer; END IF;
 pin_id:=NULL;
 IF st ? 'templateItemId' THEN
  IF jsonb_typeof(st->'templateItemId') IS DISTINCT FROM 'string' THEN RAISE EXCEPTION 'invalid_template_pin' USING ERRCODE='23514'; END IF;
  pin_id:=(st->>'templateItemId')::uuid;
  -- Lock the exact item and parent revision; never resolve a mutable code to latest.
  SELECT t.status,it.name,it.planned_duration_days,it.stage_id,it.verification_required INTO pin
  FROM public.step_template_items it JOIN public.step_templates t ON t.id=it.template_id
  WHERE it.id=pin_id FOR SHARE OF t,it;
  IF NOT FOUND THEN RAISE EXCEPTION 'invalid_template_pin' USING ERRCODE='23514'; END IF;
  SELECT old_st.* INTO previous_pin FROM public.listing_versions lv
  JOIN public.shipments old_sh ON old_sh.listing_version_id=lv.id JOIN public.shipment_steps old_st ON old_st.shipment_id=old_sh.id
  WHERE lv.listing_id=l.id AND lv.revision=l.current_revision AND old_sh.shipment_number=i AND old_st.sequence_no=j AND old_st.template_item_id=pin_id;
  IF FOUND THEN
   -- A historical published/retired item keeps the exact copied Step fields.
   -- Listing-specific owner, cost and evidence stay subject to existing rules.
   IF pin.status NOT IN ('published','retired') OR previous_pin.name IS DISTINCT FROM st->>'name'
    OR previous_pin.planned_duration_days IS DISTINCT FROM (st->>'durationDays')::integer
    OR previous_pin.stage_id IS DISTINCT FROM stageid OR previous_pin.verification_required IS DISTINCT FROM (st->>'verificationRequired')::boolean
   THEN RAISE EXCEPTION 'template_pin_changed' USING ERRCODE='23514'; END IF;
  ELSE
   IF pin.status IS DISTINCT FROM 'published' OR pin.name IS DISTINCT FROM st->>'name'
    OR pin.planned_duration_days IS DISTINCT FROM (st->>'durationDays')::integer
    OR pin.stage_id IS DISTINCT FROM stageid OR pin.verification_required IS DISTINCT FROM (st->>'verificationRequired')::boolean
   THEN RAISE EXCEPTION 'invalid_template_pin' USING ERRCODE='23514'; END IF;
  END IF;
 END IF;
 INSERT INTO public.shipment_steps(shipment_id,template_item_id,sequence_no,name,owner_kind,planned_duration_days,planned_cost_cents,stage_id,verification_required) VALUES(sid,pin_id,j,st->>'name',st->>'ownerKind',(st->>'durationDays')::integer,(st->>'costCents')::bigint,stageid,(st->>'verificationRequired')::boolean) RETURNING id INTO stid;
 FOR req IN SELECT value FROM jsonb_array_elements(st->'requiredDocuments') LOOP
 INSERT INTO public.shipment_step_requirements(step_id,document_type) VALUES(stid,req#>>'{}');
 END LOOP;
 END LOOP;
 END LOOP;
 FOR doc IN SELECT value FROM jsonb_array_elements(p_plan->'documentVersionIds') LOOP
 INSERT INTO public.document_links(document_version_id,listing_version_id,purpose,linked_by) VALUES((doc#>>'{}')::uuid,v,'listing_evidence',p_actor);
 END LOOP;
 SELECT * INTO STRICT totals FROM public.listing_plan_totals WHERE listing_version_id=v;
 IF totals.calculated_target_cents<>target OR totals.calculated_sale_cents<>sale OR totals.calculated_cycle_days<>cycle THEN RAISE EXCEPTION 'plan totals mismatch'; END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','listing.plan_saved','listing',l.id,jsonb_build_object('revision',rev));
 RETURN jsonb_build_object('id',l.id,'revision',rev,'version',l.version+1,'totals',jsonb_build_object('target',target::text,'sale',sale::text,'cycle',cycle,'gross',(sale-target)::text));
END $$;
-- Published and listing-compatible Step options only. Reuse the exact existing
-- approved-manager/listing.create predicate; never expose drafts or retired options.
-- This read capability is not a publication or financial authority.
CREATE FUNCTION public.configuration_published_step_items(p_actor uuid,p_offset integer)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE items jsonb;
BEGIN
 IF p_offset IS NULL OR p_offset NOT BETWEEN 0 AND 100000 THEN RAISE EXCEPTION 'invalid template offset' USING ERRCODE='22023'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.parties p JOIN public.users u ON u.id=p.user_id
 JOIN public.manager_profiles m ON m.party_id=p.id JOIN public.party_roles pr ON pr.party_id=p.id AND pr.role_code='manager' AND pr.status='active'
 WHERE u.id=p_actor AND u.account_type='customer' AND u.status='active' AND p.status='active' AND p.kyc_status='approved'
 AND EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id AND r.is_active JOIN public.role_permissions rp ON rp.role_id=r.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=u.id AND ur.revoked_at IS NULL AND pm.code='listing.create')
 AND NOT EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('listing_block','account_suspension') AND x.effective_from<=statement_timestamp() AND (x.effective_to IS NULL OR x.effective_to>statement_timestamp()) AND x.released_at IS NULL))
 THEN RAISE EXCEPTION 'manager_required' USING ERRCODE='42501'; END IF;
 SELECT coalesce(jsonb_agg(q.item ORDER BY q.code,q.revision,q.sequence_no,q.id),'[]'::jsonb) INTO items
 FROM (SELECT t.code,t.revision,i.sequence_no,i.id,
 jsonb_build_object('id',i.id,'templateId',t.id,'templateCode',t.code,'templateRevision',t.revision,
 'templateName',t.name,'sequence',i.sequence_no,'name',i.name,'durationDays',i.planned_duration_days,
 'stageNo',s.stage_no,'verificationRequired',i.verification_required) item
 FROM public.step_templates t JOIN public.step_template_items i ON i.template_id=t.id
 LEFT JOIN public.shipment_stages s ON s.id=i.stage_id
 WHERE t.status='published' AND i.planned_duration_days BETWEEN 0 AND 365
 AND length(i.name) BETWEEN 1 AND 200 AND i.name=btrim(i.name)
 AND length(btrim(t.code)) BETWEEN 1 AND 200 AND length(btrim(t.name)) BETWEEN 1 AND 200
 AND (i.stage_id IS NULL OR s.stage_no BETWEEN 1 AND 5)
 ORDER BY t.code,t.revision,i.sequence_no,i.id OFFSET p_offset LIMIT 101) q;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(items)>100 THEN items-100 ELSE items END,
 'offset',p_offset,'hasMore',jsonb_array_length(items)>100 AND p_offset<100000,'publicationAuthority',false);
END $$;
REVOKE ALL ON FUNCTION public.configuration_published_step_items(uuid,integer) FROM PUBLIC,shehnat_api_staff_review;
GRANT EXECUTE ON FUNCTION public.configuration_published_step_items(uuid,integer) TO shehnat_api_trade;
COMMIT;
