BEGIN;
SET LOCAL search_path=public,pg_catalog;
INSERT INTO system_settings(key,value,value_type,category,is_editable) VALUES('trade.shipment_execution_enabled','false','boolean','trade',false) ON CONFLICT(key) DO NOTHING;
CREATE FUNCTION public.shipment_execution_enabled() RETURNS boolean LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$ SELECT coalesce((SELECT value='true'::jsonb FROM public.system_settings WHERE key='trade.shipment_execution_enabled'),false) $$;
CREATE TABLE public.shipment_execution_runs(shipment_id uuid PRIMARY KEY REFERENCES public.shipments(id),activated_by uuid NOT NULL REFERENCES public.users(id),activated_at timestamptz NOT NULL DEFAULT now(),version integer NOT NULL DEFAULT 1 CHECK(version>0));
CREATE TABLE public.shipment_execution_evidence(step_id uuid NOT NULL REFERENCES public.shipment_steps(id),document_type text NOT NULL,document_version_id uuid NOT NULL REFERENCES public.document_versions(id),linked_by uuid NOT NULL REFERENCES public.users(id),created_at timestamptz NOT NULL DEFAULT now(),PRIMARY KEY(step_id,document_type,document_version_id));
CREATE TABLE public.shipment_execution_history(id uuid PRIMARY KEY DEFAULT uuidv7(),shipment_id uuid NOT NULL REFERENCES public.shipments(id),step_id uuid REFERENCES public.shipment_steps(id),actor_id uuid NOT NULL REFERENCES public.users(id),action text NOT NULL,version integer NOT NULL,created_at timestamptz NOT NULL DEFAULT now(),UNIQUE(shipment_id,version));
CREATE TRIGGER immutable_shipment_execution_history BEFORE UPDATE OR DELETE ON public.shipment_execution_history FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_shipment_execution_evidence BEFORE UPDATE OR DELETE ON public.shipment_execution_evidence FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE OR REPLACE FUNCTION trade_guard_version_children() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE vid uuid; sid uuid; l listings%ROWTYPE; rev integer;
BEGIN
 IF TG_TABLE_NAME IN ('listing_parties','listing_deposit_waivers','listing_market_assessments','shipments') THEN
   IF TG_OP='DELETE' THEN vid:=OLD.listing_version_id; ELSE vid:=NEW.listing_version_id; END IF;
   IF TG_OP='UPDATE' AND OLD.listing_version_id<>NEW.listing_version_id THEN RAISE EXCEPTION 'cannot move version child'; END IF;
 ELSIF TG_TABLE_NAME IN ('shipment_items','shipment_steps') THEN
   IF TG_OP='DELETE' THEN sid:=OLD.shipment_id; ELSE sid:=NEW.shipment_id; END IF;
   IF TG_OP='UPDATE' AND OLD.shipment_id<>NEW.shipment_id THEN RAISE EXCEPTION 'cannot move shipment child'; END IF;
   SELECT listing_version_id INTO vid FROM shipments WHERE id=sid;
 ELSE
   IF TG_OP='DELETE' THEN SELECT sh.listing_version_id INTO vid FROM shipment_steps st JOIN shipments sh ON sh.id=st.shipment_id WHERE st.id=OLD.step_id;
   ELSE SELECT sh.listing_version_id INTO vid FROM shipment_steps st JOIN shipments sh ON sh.id=st.shipment_id WHERE st.id=NEW.step_id; END IF;
   IF TG_OP='UPDATE' AND OLD.step_id<>NEW.step_id THEN RAISE EXCEPTION 'cannot move requirement'; END IF;
 END IF;
 SELECT ls.* INTO l FROM listing_versions v JOIN listings ls ON ls.id=v.listing_id WHERE v.id=vid FOR UPDATE OF ls;
 SELECT revision INTO rev FROM listing_versions WHERE id=vid;
 -- Once submitted, a revision and its children are frozen. Reviewer assessments are appended separately.
 IF TG_TABLE_NAME='shipment_steps' AND TG_OP='UPDATE' AND l.status='live' AND l.approved_version_id=vid AND (to_jsonb(NEW)-'status'-'completed_by'-'completed_at'-'verified_by'-'verified_at'-'skip_reason') IS NOT DISTINCT FROM (to_jsonb(OLD)-'status'-'completed_by'-'completed_at'-'verified_by'-'verified_at'-'skip_reason') THEN RETURN NEW; END IF;
 IF TG_TABLE_NAME='listing_market_assessments' THEN
   IF TG_OP<>'INSERT' OR l.status NOT IN ('draft','in_review') OR rev<>l.current_revision THEN RAISE EXCEPTION 'assessment not on current review'; END IF;
 ELSE
   IF l.status IS DISTINCT FROM 'draft' OR rev<>l.current_revision THEN RAISE EXCEPTION 'revision plan frozen; create new revision'; END IF;
 END IF;
 IF TG_OP='DELETE' THEN RETURN OLD; END IF;
 RETURN NEW;
END $$;
CREATE OR REPLACE FUNCTION trade_guard_step_state() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE n integer;
BEGIN
 IF TG_OP='UPDATE' AND OLD.status IS DISTINCT FROM NEW.status THEN
 IF NOT public.shipment_execution_enabled() OR NOT EXISTS(SELECT 1 FROM public.shipment_execution_runs WHERE shipment_id=NEW.shipment_id) OR NOT ((OLD.status='pending' AND NEW.status='in_progress') OR (OLD.status='in_progress' AND NEW.status='done') OR (OLD.status='done' AND NEW.status='verified' AND OLD.verification_required)) THEN RAISE EXCEPTION 'invalid shipment execution transition'; END IF;
 RETURN NEW;
 END IF;
 IF NEW.status<>'pending' OR NEW.completed_by IS NOT NULL OR NEW.completed_at IS NOT NULL OR NEW.verified_by IS NOT NULL OR NEW.verified_at IS NOT NULL OR NEW.skip_reason IS NOT NULL THEN RAISE EXCEPTION 'shipment execution adapter not enabled'; END IF;
 IF NEW.stage_id IS NOT NULL THEN
   SELECT stage_no INTO n FROM shipment_stages WHERE id=NEW.stage_id;
   IF n NOT BETWEEN 1 AND 5 THEN RAISE EXCEPTION 'steps may tag only execution stages 1–5'; END IF;
 END IF;
 RETURN NEW;
END $$;
CREATE FUNCTION public.shipment_actor(p_actor uuid,p_manager uuid) RETURNS text LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF EXISTS(SELECT 1 FROM public.users u JOIN public.parties p ON p.user_id=u.id JOIN public.party_roles r ON r.party_id=p.id WHERE u.id=p_actor AND u.account_type='customer' AND u.status='active' AND p.id=p_manager AND p.status='active' AND p.kyc_status='approved' AND r.role_code='manager' AND r.status='active' AND NOT EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('account_suspension','listing_block') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL)) THEN RETURN 'manager'; END IF;
 IF EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id JOIN public.roles ro ON ro.id=ur.role_id WHERE u.id=p_actor AND u.account_type='staff' AND u.status='active' AND ur.revoked_at IS NULL AND ro.is_active AND ro.code IN ('operations','owner')) THEN RETURN 'operations'; END IF;
 RAISE EXCEPTION 'shipment forbidden' USING ERRCODE='42501';
END $$;
CREATE FUNCTION public.shipment_execute(p_actor uuid,p_shipment uuid,p_step uuid,p_version integer,p_action text,p_evidence jsonb) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE l public.listings%ROWTYPE; sh public.shipments%ROWTYPE; st public.shipment_steps%ROWTYPE; run public.shipment_execution_runs%ROWTYPE; who text; doc record; stage integer; target numeric;
BEGIN
 IF p_action IS NULL OR p_action NOT IN ('activate','start','complete','verify') OR p_version IS NULL OR p_version<0 OR jsonb_typeof(p_evidence) IS DISTINCT FROM 'array' OR jsonb_array_length(p_evidence)>30 OR (p_action<>'complete' AND jsonb_array_length(p_evidence)>0) THEN RAISE EXCEPTION 'invalid execution command' USING ERRCODE='22023'; END IF;
 SELECT * INTO sh FROM public.shipments WHERE id=p_shipment;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT ls.* INTO l FROM public.listings ls JOIN public.listing_versions v ON v.listing_id=ls.id WHERE v.id=sh.listing_version_id FOR UPDATE OF ls;
 who:=public.shipment_actor(p_actor,l.manager_party_id);
 IF NOT public.shipment_execution_enabled() THEN RAISE EXCEPTION 'shipment execution disabled' USING ERRCODE='55000'; END IF;
 IF l.status<>'live' OR l.approved_version_id IS DISTINCT FROM sh.listing_version_id OR EXISTS(SELECT 1 FROM public.listing_cancellations WHERE listing_id=l.id AND status IN ('proposed','approved','executed')) THEN RAISE EXCEPTION 'listing execution unavailable'; END IF;
 SELECT funding_target_cents INTO target FROM public.listing_versions WHERE id=l.approved_version_id;
 IF (SELECT coalesce(sum(c.amount_cents-coalesce(r.amount_cents,0)),0) FROM public.contributions c LEFT JOIN public.contribution_refunds r ON r.contribution_id=c.id WHERE c.listing_id=l.id) IS DISTINCT FROM target THEN RAISE EXCEPTION 'full funding required'; END IF;
 IF p_action='activate' THEN
 IF p_step IS NOT NULL OR p_version<>0 OR who<>'operations' THEN RAISE EXCEPTION 'operations activation required' USING ERRCODE='42501'; END IF;
 IF (SELECT b.balance_cents FROM public.ledger_accounts a JOIN public.ledger_balances b ON b.account_id=a.id WHERE a.listing_id=l.id AND a.kind='escrow') IS DISTINCT FROM target THEN RAISE EXCEPTION 'escrow mismatch'; END IF;
 INSERT INTO public.shipment_execution_runs(shipment_id,activated_by) VALUES(sh.id,p_actor) RETURNING * INTO run;
 INSERT INTO public.shipment_stage_history(shipment_id,stage_id) SELECT sh.id,id FROM public.shipment_stages WHERE stage_no=0 ON CONFLICT DO NOTHING;
 ELSE
 SELECT * INTO run FROM public.shipment_execution_runs WHERE shipment_id=sh.id FOR UPDATE;
 IF NOT FOUND OR run.version<>p_version THEN RAISE EXCEPTION 'stale shipment version' USING ERRCODE='40001'; END IF;
 SELECT * INTO st FROM public.shipment_steps WHERE id=p_step AND shipment_id=sh.id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF p_action IN ('start','complete') AND (st.owner_kind<>who OR (st.owner_user_id IS NOT NULL AND st.owner_user_id<>p_actor)) THEN RAISE EXCEPTION 'step owner required' USING ERRCODE='42501'; END IF;
 IF p_action='start' AND st.status='pending' THEN
 IF EXISTS(SELECT 1 FROM public.shipment_steps x WHERE x.shipment_id=sh.id AND x.sequence_no<st.sequence_no AND NOT(x.status='verified' OR (x.status='done' AND NOT x.verification_required))) THEN RAISE EXCEPTION 'prior steps incomplete'; END IF;
 UPDATE public.shipment_steps SET status='in_progress' WHERE id=st.id;
 ELSIF p_action='complete' AND st.status='in_progress' THEN
 FOR doc IN SELECT * FROM jsonb_to_recordset(p_evidence) AS x("documentType" text,"documentVersionId" uuid) LOOP
 IF NOT EXISTS(SELECT 1 FROM public.shipment_step_requirements q JOIN public.document_versions dv ON dv.id=doc."documentVersionId" JOIN public.documents d ON d.id=dv.document_id WHERE q.step_id=st.id AND q.document_type=doc."documentType" AND d.document_type=q.document_type AND d.owner_party_id=l.manager_party_id AND d.status='active' AND dv.scan_status='clean') THEN RAISE EXCEPTION 'invalid shipment evidence'; END IF;
 INSERT INTO public.shipment_execution_evidence(step_id,document_type,document_version_id,linked_by) VALUES(st.id,doc."documentType",doc."documentVersionId",p_actor);
 END LOOP;
 IF EXISTS(SELECT 1 FROM public.shipment_step_requirements q WHERE q.step_id=st.id AND q.required AND NOT EXISTS(SELECT 1 FROM public.shipment_execution_evidence e WHERE e.step_id=st.id AND e.document_type=q.document_type)) THEN RAISE EXCEPTION 'mandatory evidence missing'; END IF;
 UPDATE public.shipment_steps SET status='done',completed_by=p_actor,completed_at=now() WHERE id=st.id;
 ELSIF p_action='verify' AND st.status='done' AND st.verification_required THEN
 IF who<>'operations' OR st.completed_by=p_actor THEN RAISE EXCEPTION 'independent verification required' USING ERRCODE='42501'; END IF;
 IF EXISTS(SELECT 1 FROM public.shipment_step_requirements q WHERE q.step_id=st.id AND q.required AND NOT EXISTS(SELECT 1 FROM public.shipment_execution_evidence e JOIN public.document_versions dv ON dv.id=e.document_version_id JOIN public.documents d ON d.id=dv.document_id WHERE e.step_id=st.id AND e.document_type=q.document_type AND d.status='active' AND dv.scan_status='clean')) THEN RAISE EXCEPTION 'mandatory evidence unavailable'; END IF;
 UPDATE public.shipment_steps SET status='verified',verified_by=p_actor,verified_at=now() WHERE id=st.id;
 ELSE RAISE EXCEPTION 'invalid step transition' USING ERRCODE='40001'; END IF;
 UPDATE public.shipment_execution_runs SET version=version+1 WHERE shipment_id=sh.id RETURNING * INTO run;
 END IF;
 SELECT derived_stage INTO stage FROM public.shipment_progress WHERE shipment_id=sh.id;
 INSERT INTO public.shipment_stage_history(shipment_id,stage_id) SELECT sh.id,id FROM public.shipment_stages WHERE stage_no BETWEEN 1 AND stage ON CONFLICT DO NOTHING;
 INSERT INTO public.shipment_execution_history(shipment_id,step_id,actor_id,action,version) VALUES(sh.id,p_step,p_actor,p_action,run.version);
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','shipment.'||p_action,'shipment',sh.id,jsonb_build_object('stepId',p_step,'version',run.version,'stage',stage));
 RETURN jsonb_build_object('shipmentId',sh.id,'version',run.version,'derivedStage',stage);
END $$;
CREATE FUNCTION public.shipment_execution_read(p_actor uuid,p_shipment uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE sh public.shipments%ROWTYPE; l public.listings%ROWTYPE;
BEGIN
 SELECT * INTO sh FROM public.shipments WHERE id=p_shipment;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT ls.* INTO l FROM public.listings ls JOIN public.listing_versions v ON v.listing_id=ls.id WHERE v.id=sh.listing_version_id;
 PERFORM public.shipment_actor(p_actor,l.manager_party_id);
 IF l.approved_version_id IS DISTINCT FROM sh.listing_version_id THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 RETURN jsonb_build_object('shipmentId',sh.id,'version',coalesce((SELECT version FROM public.shipment_execution_runs WHERE shipment_id=sh.id),0),'derivedStage',(SELECT derived_stage FROM public.shipment_progress WHERE shipment_id=sh.id),'steps',coalesce((SELECT jsonb_agg(to_jsonb(s) ORDER BY sequence_no) FROM public.shipment_steps s WHERE shipment_id=sh.id),'[]'::jsonb),'history',coalesce((SELECT jsonb_agg(to_jsonb(h) ORDER BY version) FROM public.shipment_execution_history h WHERE shipment_id=sh.id),'[]'::jsonb));
END $$;
REVOKE ALL ON FUNCTION public.shipment_execution_enabled(),public.shipment_actor(uuid,uuid),public.shipment_execute(uuid,uuid,uuid,integer,text,jsonb),public.shipment_execution_read(uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.shipment_execute(uuid,uuid,uuid,integer,text,jsonb),public.shipment_execution_read(uuid,uuid) TO shehnat_api_trade;
COMMIT;
