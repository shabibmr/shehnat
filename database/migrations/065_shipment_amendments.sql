BEGIN;
SET LOCAL search_path=public,pg_catalog;
INSERT INTO public.system_settings(key,value,value_type,category,is_editable) VALUES('trade.shipment_amendments_enabled','false','boolean','trade',false) ON CONFLICT(key) DO NOTHING;
CREATE FUNCTION public.shipment_amendments_enabled() RETURNS boolean LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $gate$
 SELECT coalesce((SELECT value='true'::jsonb FROM public.system_settings WHERE key='trade.shipment_amendments_enabled'),false)
$gate$;
INSERT INTO public.system_settings(key,value,value_type,category,is_editable) VALUES('finance.shipment_zero_writeoff_enabled','false','boolean','finance',false) ON CONFLICT(key) DO NOTHING;
CREATE FUNCTION public.shipment_zero_writeoff_enabled() RETURNS boolean LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $gate$
 SELECT coalesce((SELECT value='true'::jsonb FROM public.system_settings WHERE key='finance.shipment_zero_writeoff_enabled'),false)
$gate$;
CREATE TABLE public.shipment_amendment_requests(
 change_id uuid PRIMARY KEY REFERENCES public.shipment_plan_changes(id),
 step_id uuid NOT NULL REFERENCES public.shipment_steps(id),
 kind text NOT NULL CHECK(kind IN ('duration','owner','reorder','stage','skip','assigned_user','cost','add','remove')),
 base_revision integer NOT NULL CHECK(base_revision>=0),
 execution_version integer NOT NULL CHECK(execution_version>=0),
 evidence_version_id uuid NOT NULL REFERENCES public.document_versions(id),
 request_key text NOT NULL,
 requested_by uuid NOT NULL REFERENCES public.users(id),
 proposed_value jsonb NOT NULL,
 version integer NOT NULL DEFAULT 1 CHECK(version>0),
 status text NOT NULL DEFAULT 'proposed' CHECK(status IN ('proposed','reviewed','applied','rejected','cancelled')),
 reviewer_id uuid REFERENCES public.users(id), finance_id uuid REFERENCES public.users(id),
 applied_revision integer CHECK(applied_revision>0), applied_at timestamptz,
 last_actor_id uuid REFERENCES public.users(id), last_action text, decision_reason text,
 UNIQUE(requested_by,request_key),
 CHECK(reviewer_id IS NULL OR reviewer_id<>requested_by),
 CHECK(finance_id IS NULL OR (finance_id<>requested_by AND finance_id<>reviewer_id)),
 CHECK((status='applied')=(applied_revision IS NOT NULL AND applied_at IS NOT NULL))
);
ALTER TABLE public.shipment_steps ADD COLUMN amendment_origin_id uuid UNIQUE REFERENCES public.shipment_amendment_requests(change_id);
CREATE INDEX ix_amendment_step ON public.shipment_amendment_requests(step_id,status);
CREATE TABLE public.shipment_incident_reports(
 id uuid PRIMARY KEY DEFAULT uuidv7(),
 shipment_id uuid NOT NULL REFERENCES public.shipments(id),
 incident_kind text NOT NULL CHECK(incident_kind IN ('delay','lost','seized','rejected','unpaid')),
 proposed_outcome text CHECK(proposed_outcome IN ('write_off','resale')),
 reason text NOT NULL CHECK(length(btrim(reason)) BETWEEN 1 AND 1000),
 evidence_version_id uuid NOT NULL REFERENCES public.document_versions(id),
 requested_by uuid NOT NULL REFERENCES public.users(id),
 request_key text NOT NULL, created_at timestamptz NOT NULL DEFAULT now(),
 status text NOT NULL DEFAULT 'reported' CHECK(status IN ('reported','reviewed','resolved','rejected')),
 version integer NOT NULL DEFAULT 1 CHECK(version>0),
 reviewed_by uuid REFERENCES public.users(id),
 last_actor_id uuid REFERENCES public.users(id), last_action text, decision_reason text,
 UNIQUE(requested_by,request_key),
 CHECK((incident_kind='delay')=(proposed_outcome IS NULL)),
 CHECK(reviewed_by IS NULL OR reviewed_by<>requested_by)
);
ALTER TABLE public.shipment_resolutions ADD COLUMN incident_id uuid UNIQUE REFERENCES public.shipment_incident_reports(id), ADD COLUMN executed_by uuid REFERENCES public.users(id), ADD COLUMN executed_at timestamptz, ADD COLUMN execution_reason text;
CREATE UNIQUE INDEX uq_executed_shipment_resolution ON public.shipment_resolutions(shipment_id) WHERE status='executed';
CREATE INDEX ix_incident_shipment ON public.shipment_incident_reports(shipment_id,status);
CREATE TABLE public.shipment_change_events(
 id uuid PRIMARY KEY DEFAULT uuidv7(), amendment_id uuid REFERENCES public.shipment_amendment_requests(change_id), incident_id uuid REFERENCES public.shipment_incident_reports(id),
 actor_id uuid NOT NULL REFERENCES public.users(id), action text NOT NULL, version integer NOT NULL, reason text NOT NULL, created_at timestamptz NOT NULL DEFAULT now(),
 CHECK((amendment_id IS NULL)<>(incident_id IS NULL)), UNIQUE(amendment_id,version), UNIQUE(incident_id,version)
);
ALTER TABLE public.shipment_amendment_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.shipment_incident_reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.shipment_change_events ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.shipment_amendment_requests,public.shipment_incident_reports,public.shipment_change_events FROM PUBLIC;
CREATE TRIGGER immutable_shipment_change_event BEFORE UPDATE OR DELETE ON public.shipment_change_events FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE FUNCTION public.amendment_reviewer(p_actor uuid,p_shipment uuid) RETURNS boolean LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $review$
 SELECT EXISTS(SELECT 1 FROM public.shipments sh JOIN public.listings l ON l.approved_version_id=sh.listing_version_id JOIN public.users u ON u.id=p_actor AND u.status='active' AND u.account_type='staff' JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles r ON r.id=ur.role_id AND r.is_active JOIN public.role_permissions rp ON rp.role_id=r.id JOIN public.permissions p ON p.id=rp.permission_id AND p.code='listing.approve' WHERE sh.id=p_shipment AND (r.code='owner' OR (r.code='reviewer' AND EXISTS(SELECT 1 FROM public.approval_requests ar JOIN public.approval_subjects a ON a.id=ar.subject_id WHERE a.listing_version_id=sh.listing_version_id AND ar.status='approved' AND ar.assigned_to=p_actor))))
$review$;
CREATE FUNCTION public.amendment_read_actor(p_actor uuid,p_shipment uuid) RETURNS void LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $read$
BEGIN
 IF NOT public.amendment_reviewer(p_actor,p_shipment) THEN PERFORM public.sale_actor(p_actor,p_shipment); END IF;
END $read$;
CREATE FUNCTION public.shipment_written_off(p_shipment uuid) RETURNS boolean LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $written$
 SELECT EXISTS(SELECT 1 FROM public.shipment_resolutions WHERE shipment_id=p_shipment AND resolution_type='write_off' AND status='executed' AND incident_id IS NOT NULL)
$written$;
CREATE FUNCTION public.amendment_context(p_shipment uuid) RETURNS uuid LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $context$
DECLARE l public.listings%ROWTYPE;
BEGIN
 SELECT ls.* INTO l FROM public.shipments sh JOIN public.listings ls ON ls.approved_version_id=sh.listing_version_id WHERE sh.id=p_shipment FOR UPDATE OF ls;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF l.status<>'live' OR public.shipment_written_off(p_shipment) OR EXISTS(SELECT 1 FROM public.listing_cancellations WHERE listing_id=l.id AND status IN ('proposed','approved','executed')) OR EXISTS(SELECT 1 FROM public.settlements WHERE listing_id=l.id) THEN RAISE EXCEPTION 'shipment unavailable' USING ERRCODE='40001'; END IF;
 RETURN l.id;
END $context$;
CREATE FUNCTION public.amendment_check_cash(p_listing uuid) RETURNS void LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $cash$
DECLARE target numeric; initial numeric; actual numeric; net numeric; v uuid;
BEGIN
 SELECT l.approved_version_id,lv.funding_target_cents INTO v,target FROM public.listings l JOIN public.listing_versions lv ON lv.id=l.approved_version_id WHERE l.id=p_listing FOR UPDATE OF l;
 initial:=public.initial_funded_capital(p_listing);
 IF initial=target THEN PERFORM public.proceeds_check_cash(p_listing,0); PERFORM public.proceeds_check_capital(p_listing,NULL); RETURN; END IF;
 SELECT raised_cents-refunded_cents INTO net FROM public.listing_capital_summary WHERE listing_id=p_listing;
 SELECT b.balance_cents INTO actual FROM public.ledger_accounts a JOIN public.ledger_balances b ON b.account_id=a.id WHERE a.listing_id=p_listing AND a.kind='escrow';
 IF initial<0 OR initial>target OR net IS DISTINCT FROM initial OR actual IS DISTINCT FROM net OR EXISTS(SELECT 1 FROM public.contribution_refunds WHERE listing_id=p_listing) OR EXISTS(SELECT 1 FROM public.shipment_execution_runs r JOIN public.shipments sh ON sh.id=r.shipment_id WHERE sh.listing_version_id=v) OR EXISTS(SELECT 1 FROM public.shipment_expenses e JOIN public.shipments sh ON sh.id=e.shipment_id WHERE sh.listing_version_id=v) OR EXISTS(SELECT 1 FROM public.shipment_sale_receipts r JOIN public.shipments sh ON sh.id=r.shipment_id WHERE sh.listing_version_id=v) THEN RAISE EXCEPTION 'preactivation capital reconciliation mismatch' USING ERRCODE='23514'; END IF;
END $cash$;
CREATE FUNCTION public.amendment_financial_policy(p_version uuid) RETURNS void LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $policy$
BEGIN
 IF NOT public.internal_funding_enabled() THEN RAISE EXCEPTION 'financial execution disabled' USING ERRCODE='55000'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.listing_versions v JOIN public.financial_rule_versions f ON f.id=v.financial_rule_version_id WHERE v.id=p_version AND f.status='approved' AND f.effective_from<=now() AND (f.effective_to IS NULL OR f.effective_to>now())) THEN RAISE EXCEPTION 'effective financial rule required' USING ERRCODE='23514'; END IF;
 IF EXISTS(SELECT 1 FROM public.listing_shareholder_approvals WHERE listing_version_id=p_version) AND NOT public.shareholder_funding_enabled() THEN RAISE EXCEPTION 'shareholder policy not activated' USING ERRCODE='55000'; END IF;
END $policy$;
CREATE FUNCTION public.amendment_assignee_valid(p_shipment uuid,p_kind text,p_actor uuid) RETURNS boolean LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $assignee$
 SELECT p_actor IS NULL OR (CASE WHEN p_kind='operations' THEN EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id JOIN public.roles r ON r.id=ur.role_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND ur.revoked_at IS NULL AND r.is_active AND r.code IN ('operations','owner')) WHEN p_kind='manager' THEN EXISTS(SELECT 1 FROM public.shipments sh JOIN public.listings l ON l.approved_version_id=sh.listing_version_id JOIN public.parties p ON p.id=l.manager_party_id JOIN public.users u ON u.id=p.user_id JOIN public.party_roles pr ON pr.party_id=p.id AND pr.role_code='manager' AND pr.status='active' WHERE sh.id=p_shipment AND u.id=p_actor AND u.status='active' AND u.account_type='customer' AND p.status='active' AND p.kyc_status='approved' AND NOT EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('listing_block','account_suspension') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL)) ELSE false END)
$assignee$;
ALTER TABLE public.shipment_sale_evidence DROP CONSTRAINT shipment_sale_evidence_purpose_check;
ALTER TABLE public.shipment_sale_evidence ADD CONSTRAINT shipment_sale_evidence_purpose_check CHECK(purpose IN ('sale_invoice','sale_receipt','sale_shortfall','proceeds_evidence','amendment_evidence','incident_evidence'));
CREATE OR REPLACE FUNCTION public.sale_evidence_upload(p_actor uuid,p_shipment uuid,p_type text,p_filename text,p_mime text,p_size bigint,p_hash text,p_storage text,p_key text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE manager uuid; did uuid; vid uuid;
BEGIN
 IF p_type IN ('amendment_evidence','incident_evidence') THEN PERFORM public.amendment_context(p_shipment); ELSE PERFORM public.expense_context(p_shipment); END IF;
 manager:=public.sale_actor(p_actor,p_shipment);
 IF p_type IS NULL OR p_type NOT IN ('sale_invoice','sale_receipt','sale_shortfall','proceeds_evidence','amendment_evidence','incident_evidence') OR p_filename IS NULL OR length(p_filename) NOT BETWEEN 1 AND 200 OR p_mime IS NULL OR p_mime NOT IN ('application/pdf','image/jpeg','image/png') OR p_size IS NULL OR p_size NOT BETWEEN 1 AND 5242880 OR p_hash IS NULL OR p_hash !~ '^[0-9a-f]{64}$' OR p_storage IS NULL OR p_storage !~ '^[0-9a-f]{64}$' OR p_key IS NULL OR length(btrim(p_key)) NOT BETWEEN 1 AND 200 THEN RAISE EXCEPTION 'invalid evidence metadata' USING ERRCODE='22023'; END IF;
 INSERT INTO public.documents(owner_party_id,document_type,created_by) VALUES(manager,p_type,p_actor) RETURNING id INTO did;
 INSERT INTO public.document_versions(document_id,revision,original_filename,mime_type,size_bytes,sha256,storage_key,encryption_key_id,scan_status,uploaded_by) VALUES(did,1,p_filename,p_mime,p_size,p_hash,p_storage,p_key,'clean',p_actor) RETURNING id INTO vid;
 INSERT INTO public.shipment_sale_evidence VALUES(vid,p_shipment,p_type,p_actor);
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','sale.evidence_upload','document_version',vid);
 RETURN jsonb_build_object('documentVersionId',vid,'scanStatus','clean');
END $$;
CREATE OR REPLACE FUNCTION public.sale_evidence_read(p_actor uuid,p_shipment uuid,p_doc uuid,p_trace text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE v public.document_versions%ROWTYPE;
BEGIN
 IF NOT public.amendment_reviewer(p_actor,p_shipment) THEN PERFORM public.sale_actor(p_actor,p_shipment); END IF;
 IF length(btrim(coalesce(p_trace,''))) NOT BETWEEN 1 AND 200 THEN RAISE EXCEPTION 'invalid trace' USING ERRCODE='22023'; END IF;
 SELECT dv.* INTO v FROM public.shipment_sale_evidence e JOIN public.document_versions dv ON dv.id=e.document_version_id JOIN public.documents d ON d.id=dv.document_id WHERE e.shipment_id=p_shipment AND e.document_version_id=p_doc AND d.status='active' AND dv.scan_status='clean' AND ((e.purpose IN ('amendment_evidence','incident_evidence') AND public.amendment_reviewer(p_actor,p_shipment)) OR (NOT public.amendment_reviewer(p_actor,p_shipment) AND (e.purpose='sale_invoice' OR public.treasury_staff(p_actor) OR e.uploaded_by=p_actor)) OR (public.treasury_staff(p_actor))) FOR SHARE OF dv,d;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 INSERT INTO public.document_access_logs(document_version_id,actor_id,action,request_id) VALUES(v.id,p_actor,'download',p_trace);
 RETURN jsonb_build_object('storageKey',v.storage_key,'keyId',v.encryption_key_id,'sha256',v.sha256,'sizeBytes',v.size_bytes::text,'mimeType',v.mime_type);
END $$;
CREATE FUNCTION public.shipment_plan_revision(p_shipment uuid) RETURNS integer LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $rev$
 SELECT coalesce(max(a.applied_revision),0) FROM public.shipment_amendment_requests a JOIN public.shipment_plan_changes p ON p.id=a.change_id WHERE p.shipment_id=p_shipment AND a.status='applied'
$rev$;
-- The original steps, tags, cost, owners and sequence are never edited.
CREATE VIEW public.shipment_effective_steps AS
 SELECT s.*,coalesce((x.item->>'durationDays')::integer,s.planned_duration_days) effective_duration_days,
 coalesce(x.item->>'ownerKind',s.owner_kind) effective_owner_kind,
 coalesce((x.item->>'sequenceNo')::integer,s.sequence_no) effective_sequence_no,
 CASE WHEN x.item IS NOT NULL THEN (x.item->>'stageId')::uuid ELSE s.stage_id END effective_stage_id,
 CASE WHEN s.status='skipped' THEN 0 ELSE coalesce((x.item->>'costCents')::bigint,s.planned_cost_cents) END effective_cost_cents,
 CASE WHEN x.item IS NOT NULL THEN (x.item->>'ownerUserId')::uuid ELSE s.owner_user_id END effective_owner_user_id
 FROM public.shipment_steps s LEFT JOIN LATERAL(
 SELECT p.after_snapshot FROM public.shipment_amendment_requests a JOIN public.shipment_plan_changes p ON p.id=a.change_id
 WHERE p.shipment_id=s.shipment_id AND a.status='applied' ORDER BY a.applied_revision DESC LIMIT 1
 ) latest ON true LEFT JOIN LATERAL(SELECT j.item FROM jsonb_array_elements(latest.after_snapshot->'steps') j(item) WHERE j.item->>'id'=s.id::text) x ON true
 WHERE latest.after_snapshot IS NULL OR x.item IS NOT NULL;
-- Original plan totals never include step identities introduced by a live amendment.
CREATE OR REPLACE VIEW public.listing_plan_totals AS
 SELECT v.id AS listing_version_id,
 coalesce((SELECT sum(sh.expected_goods_cost_cents) FROM public.shipments sh WHERE sh.listing_version_id=v.id),0)+coalesce((SELECT sum(st.planned_cost_cents) FROM public.shipment_steps st JOIN public.shipments sh ON sh.id=st.shipment_id WHERE sh.listing_version_id=v.id AND st.amendment_origin_id IS NULL),0) AS calculated_target_cents,
 coalesce((SELECT sum(sh.expected_sale_cents) FROM public.shipments sh WHERE sh.listing_version_id=v.id),0) AS calculated_sale_cents,
 coalesce((SELECT max(sh.planned_start_days::bigint+coalesce((SELECT sum(st.planned_duration_days) FROM public.shipment_steps st WHERE st.shipment_id=sh.id AND st.amendment_origin_id IS NULL),0)) FROM public.shipments sh WHERE sh.listing_version_id=v.id),0) AS calculated_cycle_days FROM public.listing_versions v;
REVOKE ALL ON public.shipment_effective_steps FROM PUBLIC;
CREATE FUNCTION public.shipment_effective_cycle(p_version uuid) RETURNS integer LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $cycle$
 SELECT coalesce(max(sh.planned_start_days+coalesce((SELECT sum(CASE WHEN s.status='skipped' THEN 0 ELSE s.effective_duration_days END) FROM public.shipment_effective_steps s WHERE s.shipment_id=sh.id),0)),0)::integer FROM public.shipments sh WHERE sh.listing_version_id=p_version
$cycle$;
-- Derive a forecast only for originally fully funded listings. Do not invent
-- a funding timestamp for an open listing or use later treasury top-ups.
CREATE FUNCTION public.shipment_schedule(p_version uuid) RETURNS jsonb LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $schedule$
 SELECT jsonb_build_object('originalCycleDays',v.cycle_days,'effectiveCycleDays',public.shipment_effective_cycle(v.id),'fundedAt',t.funded_at,'revisedExpectedAt',t.funded_at+make_interval(days=>public.shipment_effective_cycle(v.id)),'late',CASE WHEN t.funded_at IS NULL OR l.status<>'live' THEN false ELSE now()>t.funded_at+make_interval(days=>public.shipment_effective_cycle(v.id)) END)
 FROM public.listing_versions v JOIN public.listings l ON l.id=v.listing_id LEFT JOIN LATERAL(
 SELECT max(c.created_at) funded_at FROM public.contributions c LEFT JOIN public.funding_requests f ON f.id=c.funding_request_id WHERE c.listing_id=l.id AND f.request_type IS DISTINCT FROM 'overrun_fill' AND public.initial_funded_capital(l.id)=v.funding_target_cents AND NOT EXISTS(SELECT 1 FROM public.contribution_refunds r WHERE r.listing_id=l.id)
 ) t ON true WHERE v.id=p_version AND l.approved_version_id=v.id
$schedule$;
-- Compliance takeover is limited to live listings with a suspended manager or
-- an active all-purpose country restriction. No financial release is implied.
CREATE FUNCTION public.shipment_manager_takeover(p_shipment uuid) RETURNS boolean LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $takeover$
 SELECT EXISTS(SELECT 1 FROM public.shipments sh JOIN public.listings l ON l.approved_version_id=sh.listing_version_id JOIN public.parties p ON p.id=l.manager_party_id JOIN public.users u ON u.id=p.user_id WHERE sh.id=p_shipment AND l.status='live' AND (u.status='suspended' OR p.status='suspended' OR EXISTS(SELECT 1 FROM public.party_roles r WHERE r.party_id=p.id AND r.role_code='manager' AND r.status='suspended') OR EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=p.id AND x.restriction_type='account_suspension' AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL) OR EXISTS(SELECT 1 FROM public.country_restrictions x WHERE x.country_id IN (p.residence_country_id,p.nationality_id) AND x.restriction_type='all' AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.revoked_at IS NULL)))
$takeover$;
CREATE FUNCTION public.shipment_step_schedule(p_shipment uuid) RETURNS jsonb LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $schedule$
 WITH forecast AS (
 SELECT s.id,s.status,s.effective_sequence_no,s.effective_duration_days,s.verification_required,
 (public.shipment_schedule(sh.listing_version_id)->>'fundedAt')::timestamptz+make_interval(days=>sh.planned_start_days+sum(CASE WHEN s.status='skipped' THEN 0 ELSE s.effective_duration_days END) OVER (ORDER BY s.effective_sequence_no)::integer) planned_end,
 (SELECT min(h.created_at) FROM public.shipment_execution_history h WHERE h.step_id=s.id AND h.action='start') started_at
 FROM public.shipment_effective_steps s JOIN public.shipments sh ON sh.id=s.shipment_id WHERE s.shipment_id=p_shipment
 ), deadlines AS (SELECT *,CASE WHEN status='in_progress' AND started_at IS NOT NULL THEN started_at+make_interval(days=>effective_duration_days) ELSE planned_end END deadline FROM forecast)
 SELECT coalesce(jsonb_agg(jsonb_build_object('stepId',id,'plannedEndAt',planned_end,'startedAt',started_at,'expectedEndAt',deadline,'late',coalesce(status IN ('pending','in_progress') AND now()>deadline,false)) ORDER BY effective_sequence_no),'[]'::jsonb) FROM deadlines
$schedule$;
CREATE OR REPLACE VIEW public.shipment_progress AS
 SELECT sh.id AS shipment_id,sh.listing_version_id,CASE WHEN EXISTS(SELECT 1 FROM public.shipment_resolutions x WHERE x.shipment_id=sh.id AND x.resolution_type='write_off' AND x.status='executed' AND x.incident_id IS NOT NULL) THEN 5 ELSE coalesce((SELECT max(s.stage_no) FROM public.shipment_stages s
 WHERE s.stage_no BETWEEN 1 AND 5
 AND NOT EXISTS (SELECT 1 FROM public.shipment_stages required WHERE required.stage_no BETWEEN 1 AND s.stage_no AND NOT EXISTS(SELECT 1 FROM public.shipment_effective_steps st WHERE st.shipment_id=sh.id AND st.effective_stage_id=required.id))
 AND NOT EXISTS (SELECT 1 FROM public.shipment_effective_steps st JOIN public.shipment_stages tag ON tag.id=st.effective_stage_id WHERE st.shipment_id=sh.id AND tag.stage_no BETWEEN 1 AND s.stage_no AND NOT (st.status IN ('verified','skipped') OR (st.status='done' AND NOT st.verification_required)))),0) END AS derived_stage FROM public.shipments sh;
CREATE FUNCTION public.amendment_snapshot(p_shipment uuid) RETURNS jsonb LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $snapshot$
 SELECT jsonb_build_object('steps',coalesce(jsonb_agg(jsonb_build_object('id',s.id,'sequenceNo',s.effective_sequence_no,'ownerKind',s.effective_owner_kind,'ownerUserId',s.effective_owner_user_id,'name',s.name,'verificationRequired',s.verification_required,'requiredDocuments',coalesce((SELECT jsonb_agg(q.document_type ORDER BY q.document_type) FROM public.shipment_step_requirements q WHERE q.step_id=s.id AND q.required),'[]'::jsonb),'durationDays',s.effective_duration_days,'stageId',s.effective_stage_id,'costCents',s.effective_cost_cents::text) ORDER BY s.effective_sequence_no),'[]'::jsonb)) FROM public.shipment_effective_steps s WHERE s.shipment_id=p_shipment
$snapshot$;
CREATE FUNCTION public.amendment_after(p_shipment uuid,p_step uuid,p_kind text,p_value jsonb) RETURNS jsonb LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $after$
DECLARE st public.shipment_effective_steps%ROWTYPE; other public.shipment_effective_steps%ROWTYPE; old jsonb; item jsonb; items jsonb:='[]'; new_item jsonb; duration integer; stage uuid; stage_num integer; owner text; destination integer; assigned uuid; cost bigint; new_id uuid; docs jsonb; add_name text; verify_required boolean;
BEGIN
 SELECT * INTO st FROM public.shipment_effective_steps WHERE id=p_step AND shipment_id=p_shipment;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF st.status<>'pending' OR EXISTS(SELECT 1 FROM public.shipment_expenses WHERE step_id=st.id) OR EXISTS(SELECT 1 FROM public.shipment_execution_evidence WHERE step_id=st.id) THEN RAISE EXCEPTION 'step already executed or financially committed' USING ERRCODE='40001'; END IF;
 IF p_kind='duration' THEN
 IF jsonb_typeof(p_value)<>'number' OR p_value::text !~ '^[0-9]{1,3}$' THEN RAISE EXCEPTION 'invalid duration' USING ERRCODE='22023'; END IF;
 duration:=p_value::text::integer;
 IF duration>365 OR duration=st.effective_duration_days THEN RAISE EXCEPTION 'invalid or unchanged duration' USING ERRCODE='22023'; END IF;
 ELSIF p_kind='owner' THEN
 owner:=p_value#>>'{}';
 IF jsonb_typeof(p_value)<>'string' OR owner NOT IN ('manager','operations') OR owner=st.effective_owner_kind OR st.effective_owner_user_id IS NOT NULL THEN RAISE EXCEPTION 'invalid owner or assigned user' USING ERRCODE='22023'; END IF;
 ELSIF p_kind='assigned_user' THEN
 IF p_value IS DISTINCT FROM 'null'::jsonb AND (jsonb_typeof(p_value)<>'string' OR (p_value#>>'{}') !~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$') THEN RAISE EXCEPTION 'invalid assignee' USING ERRCODE='22023'; END IF;
 assigned:=(p_value#>>'{}')::uuid;
 IF assigned IS NOT DISTINCT FROM st.effective_owner_user_id OR NOT public.amendment_assignee_valid(p_shipment,st.effective_owner_kind,assigned) THEN RAISE EXCEPTION 'invalid or unchanged assignee' USING ERRCODE='23514'; END IF;
 ELSIF p_kind='cost' THEN
 IF jsonb_typeof(p_value)<>'string' OR (p_value#>>'{}') !~ '^(0|[1-9][0-9]{0,9})$' THEN RAISE EXCEPTION 'invalid cost cents' USING ERRCODE='22023'; END IF;
 cost:=(p_value#>>'{}')::bigint;
 IF cost>1000000000 OR cost=st.effective_cost_cents THEN RAISE EXCEPTION 'invalid or unchanged cost' USING ERRCODE='23514'; END IF;
 ELSIF p_kind='add' THEN
 IF jsonb_typeof(p_value)<>'object' OR NOT (p_value ?& ARRAY['id','name','ownerKind','durationDays','stage','costCents','verificationRequired','requiredDocuments']) OR p_value-ARRAY['id','name','ownerKind','durationDays','stage','costCents','verificationRequired','requiredDocuments']<>'{}'::jsonb OR jsonb_typeof(p_value->'name')<>'string' OR length(btrim(p_value->>'name')) NOT BETWEEN 1 AND 200 OR jsonb_typeof(p_value->'durationDays')<>'number' OR p_value->>'durationDays' !~ '^[0-9]{1,3}$' OR jsonb_typeof(p_value->'stage')<>'number' OR p_value->>'stage' !~ '^[1-5]$' OR jsonb_typeof(p_value->'costCents')<>'string' OR p_value->>'costCents' !~ '^(0|[1-9][0-9]{0,9})$' OR jsonb_typeof(p_value->'verificationRequired')<>'boolean' OR jsonb_typeof(p_value->'requiredDocuments')<>'array' OR p_value->>'ownerKind' NOT IN ('manager','operations') THEN RAISE EXCEPTION 'invalid added step' USING ERRCODE='22023'; END IF;
 new_id:=(p_value->>'id')::uuid; duration:=(p_value->>'durationDays')::integer; cost:=(p_value->>'costCents')::bigint; add_name:=btrim(p_value->>'name'); owner:=p_value->>'ownerKind'; verify_required:=(p_value->>'verificationRequired')::boolean; docs:=p_value->'requiredDocuments';
 IF duration>365 OR cost>1000000000 OR new_id IS NULL OR EXISTS(SELECT 1 FROM public.shipment_steps WHERE id=new_id) OR (SELECT count(*) FROM public.shipment_effective_steps WHERE shipment_id=p_shipment)>=100 OR jsonb_array_length(docs)>20 OR EXISTS(SELECT 1 FROM jsonb_array_elements(docs) d WHERE jsonb_typeof(d)<>'string' OR length(btrim(d#>>'{}')) NOT BETWEEN 1 AND 100) OR (SELECT count(DISTINCT d) FROM jsonb_array_elements(docs) d)<>jsonb_array_length(docs) THEN RAISE EXCEPTION 'added step bounds or identity invalid' USING ERRCODE='23514'; END IF;
 SELECT id INTO stage FROM public.shipment_stages WHERE stage_no=(p_value->>'stage')::integer;
 IF EXISTS(SELECT 1 FROM public.shipment_effective_steps x WHERE x.shipment_id=p_shipment AND x.effective_sequence_no>st.effective_sequence_no AND (x.status<>'pending' OR EXISTS(SELECT 1 FROM public.shipment_expenses e WHERE e.step_id=x.id))) THEN RAISE EXCEPTION 'cannot move committed step' USING ERRCODE='40001'; END IF;
 ELSIF p_kind='remove' THEN
 IF p_value IS DISTINCT FROM 'null'::jsonb OR EXISTS(SELECT 1 FROM public.shipment_effective_steps x WHERE x.shipment_id=p_shipment AND x.effective_sequence_no>st.effective_sequence_no AND (x.status<>'pending' OR EXISTS(SELECT 1 FROM public.shipment_expenses e WHERE e.step_id=x.id))) THEN RAISE EXCEPTION 'cannot remove or move committed step' USING ERRCODE='40001'; END IF;
 ELSIF p_kind='stage' THEN
 IF jsonb_typeof(p_value)<>'number' OR p_value::text !~ '^[1-5]$' THEN RAISE EXCEPTION 'invalid stage tag' USING ERRCODE='22023'; END IF;
 stage_num:=p_value::text::integer;
 SELECT id INTO stage FROM public.shipment_stages WHERE stage_no=stage_num;
 IF stage IS NOT DISTINCT FROM st.effective_stage_id THEN RAISE EXCEPTION 'unchanged stage tag' USING ERRCODE='22023'; END IF;
 ELSIF p_kind='reorder' THEN
 IF jsonb_typeof(p_value)<>'number' OR p_value::text !~ '^[1-9][0-9]{0,2}$' THEN RAISE EXCEPTION 'invalid swap sequence' USING ERRCODE='22023'; END IF;
 destination:=p_value::text::integer;
 SELECT * INTO other FROM public.shipment_effective_steps WHERE shipment_id=p_shipment AND effective_sequence_no=destination;
 IF NOT FOUND OR other.id=st.id OR other.status<>'pending' OR EXISTS(SELECT 1 FROM public.shipment_expenses WHERE step_id=other.id) OR EXISTS(SELECT 1 FROM public.shipment_execution_evidence WHERE step_id=other.id) OR EXISTS(SELECT 1 FROM public.shipment_effective_steps x WHERE x.shipment_id=p_shipment AND x.status<>'pending' AND x.effective_sequence_no>=least(destination,st.effective_sequence_no)) THEN RAISE EXCEPTION 'cannot reorder executed or committed steps' USING ERRCODE='40001'; END IF;
 ELSIF p_kind='skip' THEN
 IF p_value IS DISTINCT FROM 'null'::jsonb THEN RAISE EXCEPTION 'skip does not accept a value' USING ERRCODE='22023'; END IF;
 IF EXISTS(SELECT 1 FROM public.shipment_effective_steps x WHERE x.shipment_id=p_shipment AND x.effective_sequence_no<st.effective_sequence_no AND NOT(x.status IN ('verified','skipped') OR (x.status='done' AND NOT x.verification_required))) THEN RAISE EXCEPTION 'prior steps incomplete' USING ERRCODE='40001'; END IF;
 ELSE RAISE EXCEPTION 'unsupported amendment; financial or structural policy required' USING ERRCODE='22023'; END IF;
 old:=public.amendment_snapshot(p_shipment);
 FOR item IN SELECT value FROM jsonb_array_elements(old->'steps') LOOP
 new_item:=item;
 IF p_kind='remove' AND item->>'id'=st.id::text THEN CONTINUE; END IF;
 IF p_kind IN ('add','remove') AND (item->>'sequenceNo')::integer>st.effective_sequence_no THEN new_item:=jsonb_set(item,'{sequenceNo}',to_jsonb((item->>'sequenceNo')::integer+CASE WHEN p_kind='add' THEN 1 ELSE -1 END)); END IF;
 IF item->>'id'=st.id::text THEN
 CASE p_kind
 WHEN 'duration' THEN new_item:=jsonb_set(item,'{durationDays}',to_jsonb(duration));
 WHEN 'owner' THEN new_item:=jsonb_set(item,'{ownerKind}',to_jsonb(owner));
 WHEN 'stage' THEN new_item:=jsonb_set(item,'{stageId}',to_jsonb(stage));
 WHEN 'reorder' THEN new_item:=jsonb_set(item,'{sequenceNo}',to_jsonb(destination));
 WHEN 'assigned_user' THEN new_item:=jsonb_set(item,'{ownerUserId}',coalesce(to_jsonb(assigned),'null'::jsonb));
 WHEN 'cost' THEN new_item:=jsonb_set(item,'{costCents}',to_jsonb(cost::text));
 WHEN 'add' THEN NULL;
 WHEN 'remove' THEN NULL;
 WHEN 'skip' THEN new_item:=jsonb_set(jsonb_set(item,'{durationDays}','0'),'{costCents}','"0"');
 END CASE;
 ELSIF p_kind='reorder' AND item->>'id'=other.id::text THEN new_item:=jsonb_set(item,'{sequenceNo}',to_jsonb(st.effective_sequence_no));
 END IF;
 items:=items||jsonb_build_array(new_item);
 END LOOP;
 IF p_kind='add' THEN items:=items||jsonb_build_array(jsonb_build_object('id',new_id,'sequenceNo',st.effective_sequence_no+1,'name',add_name,'ownerKind',owner,'ownerUserId',NULL,'durationDays',duration,'stageId',stage,'costCents',cost::text,'verificationRequired',verify_required,'requiredDocuments',(SELECT coalesce(jsonb_agg(d ORDER BY d),'[]'::jsonb) FROM jsonb_array_elements(docs) d))); END IF;
 IF EXISTS(SELECT 1 FROM public.shipment_stages z WHERE z.stage_no BETWEEN 1 AND 5 AND NOT EXISTS(SELECT 1 FROM jsonb_array_elements(items) t WHERE t->>'stageId'=z.id::text)) THEN RAISE EXCEPTION 'all five stage tags required' USING ERRCODE='23514'; END IF;
 RETURN jsonb_build_object('steps',(SELECT jsonb_agg(t ORDER BY (t->>'sequenceNo')::integer) FROM jsonb_array_elements(items) t));
END $after$;
CREATE FUNCTION public.amendment_guard() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $guard$
BEGIN
 IF TG_OP='DELETE' THEN RAISE EXCEPTION 'amendment history immutable'; END IF;
 IF TG_OP='INSERT' THEN
 IF NEW.status<>'proposed' OR NEW.version<>1 OR NEW.reviewer_id IS NOT NULL OR NEW.finance_id IS NOT NULL OR NOT EXISTS(SELECT 1 FROM public.shipment_plan_changes p JOIN public.shipment_steps s ON s.shipment_id=p.shipment_id WHERE p.id=NEW.change_id AND s.id=NEW.step_id AND p.requested_by=NEW.requested_by) THEN RAISE EXCEPTION 'invalid amendment request'; END IF;
 ELSE
 IF (to_jsonb(OLD)-'status'-'version'-'reviewer_id'-'finance_id'-'applied_revision'-'applied_at'-'last_actor_id'-'last_action'-'decision_reason') IS DISTINCT FROM (to_jsonb(NEW)-'status'-'version'-'reviewer_id'-'finance_id'-'applied_revision'-'applied_at'-'last_actor_id'-'last_action'-'decision_reason') OR NEW.version<>OLD.version+1 OR NOT ((OLD.status='proposed' AND NEW.status IN ('reviewed','applied','rejected','cancelled')) OR (OLD.status='reviewed' AND NEW.status IN ('applied','rejected','cancelled'))) THEN RAISE EXCEPTION 'invalid amendment transition'; END IF;
 IF OLD.reviewer_id IS NOT NULL AND NEW.reviewer_id IS DISTINCT FROM OLD.reviewer_id THEN RAISE EXCEPTION 'review immutable'; END IF;
 END IF;
 IF NEW.status IN ('reviewed','applied') AND (NOT public.shipment_amendments_enabled() OR NEW.reviewer_id IS NULL) THEN RAISE EXCEPTION 'amendment approval disabled' USING ERRCODE='55000'; END IF;
 IF NEW.status='applied' AND EXISTS(SELECT 1 FROM public.shipment_plan_changes p WHERE p.id=NEW.change_id AND p.changes_cost) AND NEW.finance_id IS NULL THEN RAISE EXCEPTION 'independent financial approval required'; END IF;
 RETURN NEW;
END $guard$;
CREATE TRIGGER guard_amendment BEFORE INSERT OR UPDATE OR DELETE ON public.shipment_amendment_requests FOR EACH ROW EXECUTE FUNCTION public.amendment_guard();
CREATE FUNCTION public.amendment_propose(p_actor uuid,p_shipment uuid,p_step uuid,p_revision integer,p_run integer,p_kind text,p_value jsonb,p_reason text,p_doc uuid,p_key text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $propose$
DECLARE lid uuid; manager uuid; cid uuid; before_plan jsonb; after_plan jsonb; a public.shipment_amendment_requests%ROWTYPE; cost_change boolean;
BEGIN
 IF p_revision IS NULL OR p_revision<0 OR p_run IS NULL OR p_run<0 OR p_kind IS NULL OR p_value IS NULL OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 OR p_key IS NULL OR p_key !~ '^[A-Za-z0-9_.:-]{1,100}$' THEN RAISE EXCEPTION 'invalid amendment' USING ERRCODE='22023'; END IF;
 lid:=public.amendment_context(p_shipment);
 SELECT manager_party_id INTO manager FROM public.listings WHERE id=lid;
 PERFORM public.shipment_actor(p_actor,manager);
 SELECT * INTO a FROM public.shipment_amendment_requests WHERE requested_by=p_actor AND request_key=p_key;
 IF FOUND THEN
 IF a.step_id<>p_step OR a.base_revision<>p_revision OR a.execution_version<>p_run OR a.kind<>p_kind OR a.proposed_value IS DISTINCT FROM p_value OR a.evidence_version_id IS DISTINCT FROM p_doc OR NOT EXISTS(SELECT 1 FROM public.shipment_plan_changes WHERE id=a.change_id AND shipment_id=p_shipment AND reason=btrim(p_reason)) THEN RAISE EXCEPTION 'amendment idempotency conflict' USING ERRCODE='40001'; END IF;
 RETURN jsonb_build_object('id',a.change_id,'status',a.status,'version',a.version,'replayed',true);
 END IF;
 IF public.shipment_plan_revision(p_shipment)<>p_revision OR coalesce((SELECT version FROM public.shipment_execution_runs WHERE shipment_id=p_shipment),0)<>p_run OR (p_kind='skip' AND p_run=0) THEN RAISE EXCEPTION 'stale plan or execution revision' USING ERRCODE='40001'; END IF;
 IF EXISTS(SELECT 1 FROM public.settlements WHERE listing_id=lid) THEN RAISE EXCEPTION 'settlement exists' USING ERRCODE='40001'; END IF;
 PERFORM public.sale_evidence_check(p_shipment,p_doc,'amendment_evidence');
 before_plan:=public.amendment_snapshot(p_shipment);
 after_plan:=public.amendment_after(p_shipment,p_step,p_kind,p_value);
 SELECT coalesce((SELECT sum((x->>'costCents')::bigint) FROM jsonb_array_elements(before_plan->'steps') x),0) IS DISTINCT FROM coalesce((SELECT sum((x->>'costCents')::bigint) FROM jsonb_array_elements(after_plan->'steps') x),0) INTO cost_change;
 INSERT INTO public.shipment_plan_changes(shipment_id,requested_by,reason,before_snapshot,after_snapshot,changes_cost) VALUES(p_shipment,p_actor,btrim(p_reason),before_plan,after_plan,cost_change) RETURNING id INTO cid;
 INSERT INTO public.shipment_amendment_requests(change_id,step_id,kind,base_revision,execution_version,evidence_version_id,request_key,requested_by,proposed_value) VALUES(cid,p_step,p_kind,p_revision,p_run,p_doc,p_key,p_actor,p_value) RETURNING * INTO a;
 INSERT INTO public.shipment_change_events(amendment_id,actor_id,action,version,reason) VALUES(cid,p_actor,'propose',1,btrim(p_reason));
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','amendment.propose','shipment_plan_change',cid);
 RETURN jsonb_build_object('id',cid,'status',a.status,'version',a.version,'financeRequired',cost_change,'replayed',false);
END $propose$;
CREATE FUNCTION public.amendment_decide(p_actor uuid,p_id uuid,p_version integer,p_action text,p_reason text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $decision$
DECLARE a public.shipment_amendment_requests%ROWTYPE; p public.shipment_plan_changes%ROWTYPE; lid uuid; v uuid; old_stage integer; new_stage integer; cycle integer; next_status text; finance uuid; reviewer uuid; run_version integer; added jsonb; new_step uuid; doc text;
BEGIN
 IF p_action IS NULL OR p_action NOT IN ('approve','finance_approve','reject','cancel') OR p_version IS NULL OR p_version<1 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid decision' USING ERRCODE='22023'; END IF;
 SELECT * INTO p FROM public.shipment_plan_changes WHERE id=p_id;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 lid:=public.amendment_context(p.shipment_id);
 SELECT approved_version_id INTO v FROM public.listings WHERE id=lid;
 SELECT * INTO a FROM public.shipment_amendment_requests WHERE change_id=p_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF p_action='cancel' AND a.requested_by=p_actor THEN PERFORM public.shipment_actor(p_actor,(SELECT manager_party_id FROM public.listings WHERE id=lid));
 ELSIF p_action='finance_approve' THEN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_actor IN (a.requested_by,a.reviewer_id) THEN RAISE EXCEPTION 'independent finance required' USING ERRCODE='42501'; END IF;
 ELSE
 IF p_actor=a.requested_by OR NOT public.amendment_reviewer(p_actor,p.shipment_id) THEN RAISE EXCEPTION 'independent reviewer required' USING ERRCODE='42501'; END IF;
 END IF;
 IF a.version=p_version+1 AND a.last_actor_id=p_actor AND a.last_action=p_action AND a.decision_reason=btrim(p_reason) THEN RETURN jsonb_build_object('id',a.change_id,'status',a.status,'version',a.version,'replayed',true); END IF;
 IF a.version<>p_version OR NOT ((a.status='proposed' AND p_action IN ('approve','reject','cancel')) OR (a.status='reviewed' AND p_action IN ('finance_approve','reject','cancel'))) THEN RAISE EXCEPTION 'stale amendment' USING ERRCODE='40001'; END IF;
 reviewer:=a.reviewer_id; finance:=a.finance_id;
 IF p_action IN ('approve','finance_approve') THEN
 IF NOT public.shipment_amendments_enabled() OR NOT public.shipment_execution_enabled() THEN RAISE EXCEPTION 'amendment execution disabled' USING ERRCODE='55000'; END IF;
 IF EXISTS(SELECT 1 FROM public.settlements WHERE listing_id=lid) OR public.shipment_plan_revision(p.shipment_id)<>a.base_revision OR coalesce((SELECT version FROM public.shipment_execution_runs WHERE shipment_id=p.shipment_id),0)<>a.execution_version OR (a.kind='skip' AND a.execution_version=0) OR public.amendment_snapshot(p.shipment_id) IS DISTINCT FROM p.before_snapshot OR public.amendment_after(p.shipment_id,a.step_id,a.kind,a.proposed_value) IS DISTINCT FROM p.after_snapshot THEN RAISE EXCEPTION 'amendment snapshot changed' USING ERRCODE='40001'; END IF;
 PERFORM public.sale_evidence_check(p.shipment_id,a.evidence_version_id,'amendment_evidence');
 PERFORM public.amendment_check_cash(lid);
 IF p.changes_cost THEN PERFORM public.amendment_financial_policy(v); END IF;
 IF p_action='approve' THEN reviewer:=p_actor; next_status:=CASE WHEN p.changes_cost THEN 'reviewed' ELSE 'applied' END;
 ELSE IF NOT public.amendment_reviewer(a.reviewer_id,p.shipment_id) THEN RAISE EXCEPTION 'reviewer no longer authorized' USING ERRCODE='42501'; END IF; finance:=p_actor; next_status:='applied'; END IF;
 ELSE next_status:=CASE p_action WHEN 'cancel' THEN 'cancelled' ELSE 'rejected' END; END IF;
 SELECT derived_stage INTO old_stage FROM public.shipment_progress WHERE shipment_id=p.shipment_id;
 UPDATE public.shipment_amendment_requests SET status=next_status,reviewer_id=reviewer,finance_id=finance,version=version+1,last_actor_id=p_actor,last_action=p_action,decision_reason=btrim(p_reason),applied_revision=CASE WHEN next_status='applied' THEN a.base_revision+1 END,applied_at=CASE WHEN next_status='applied' THEN now() END WHERE change_id=p_id RETURNING * INTO a;
 IF next_status='applied' THEN
 IF a.kind='add' THEN
 SELECT x INTO STRICT added FROM jsonb_array_elements(p.after_snapshot->'steps') x WHERE x->>'id'=a.proposed_value->>'id';
 new_step:=(added->>'id')::uuid;
 INSERT INTO public.shipment_steps(id,shipment_id,sequence_no,name,owner_kind,owner_user_id,planned_duration_days,planned_cost_cents,stage_id,verification_required,amendment_origin_id) VALUES(new_step,p.shipment_id,(SELECT coalesce(max(sequence_no),0)+1 FROM public.shipment_steps WHERE shipment_id=p.shipment_id),added->>'name',added->>'ownerKind',(added->>'ownerUserId')::uuid,(added->>'durationDays')::integer,(added->>'costCents')::bigint,(added->>'stageId')::uuid,(added->>'verificationRequired')::boolean,a.change_id);
 FOR doc IN SELECT jsonb_array_elements_text(added->'requiredDocuments') LOOP INSERT INTO public.shipment_step_requirements(step_id,document_type,required) VALUES(new_step,doc,true); END LOOP;
 END IF;
 IF a.kind='skip' THEN UPDATE public.shipment_steps SET status='skipped',skip_reason=p.reason WHERE id=a.step_id AND status='pending'; IF NOT FOUND THEN RAISE EXCEPTION 'step changed' USING ERRCODE='40001'; END IF; END IF;
 cycle:=public.shipment_effective_cycle(v);
 IF cycle NOT BETWEEN 1 AND 365 THEN RAISE EXCEPTION 'effective cycle outside approved plan bounds' USING ERRCODE='23514'; END IF;
 SELECT derived_stage INTO new_stage FROM public.shipment_progress WHERE shipment_id=p.shipment_id;
 IF new_stage<old_stage OR (a.kind<>'skip' AND new_stage<>old_stage) OR EXISTS(SELECT 1 FROM public.shipment_stage_history h JOIN public.shipment_stages z ON z.id=h.stage_id WHERE h.shipment_id=p.shipment_id AND z.stage_no>new_stage AND z.stage_no<=5) THEN RAISE EXCEPTION 'amendment changes achieved stage improperly' USING ERRCODE='23514'; END IF;
 UPDATE public.shipment_execution_runs SET version=version+1 WHERE shipment_id=p.shipment_id RETURNING version INTO run_version;
 IF run_version IS NOT NULL THEN INSERT INTO public.shipment_execution_history(shipment_id,step_id,actor_id,action,version) VALUES(p.shipment_id,a.step_id,p_actor,'amendment.'||a.kind,run_version); END IF;
 INSERT INTO public.shipment_stage_history(shipment_id,stage_id) SELECT p.shipment_id,id FROM public.shipment_stages WHERE stage_no BETWEEN 1 AND new_stage ON CONFLICT DO NOTHING;
 END IF;
 INSERT INTO public.shipment_change_events(amendment_id,actor_id,action,version,reason) VALUES(a.change_id,p_actor,p_action,a.version,btrim(p_reason));
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','amendment.'||p_action,'shipment_plan_change',a.change_id,jsonb_build_object('status',a.status,'revision',a.applied_revision,'cycleDays',cycle));
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,payload) VALUES('shipment.amendment_'||a.status,'shipment',p.shipment_id,'amendment:'||a.change_id||':'||a.version,jsonb_build_object('changeId',a.change_id,'status',a.status,'effectiveCycleDays',cycle));
 RETURN jsonb_build_object('id',a.change_id,'status',a.status,'version',a.version,'planRevision',a.applied_revision,'effectiveCycleDays',cycle,'replayed',false);
END $decision$;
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
 IF TG_TABLE_NAME='shipment_steps' AND TG_OP='INSERT' THEN
 IF NEW.amendment_origin_id IS NOT NULL THEN
 IF l.status<>'live' OR l.approved_version_id<>vid OR NOT public.shipment_amendments_enabled() OR NOT EXISTS(SELECT 1 FROM public.shipment_amendment_requests a JOIN public.shipment_plan_changes p ON p.id=a.change_id CROSS JOIN LATERAL jsonb_array_elements(p.after_snapshot->'steps') j WHERE a.change_id=NEW.amendment_origin_id AND a.kind='add' AND a.status='applied' AND p.shipment_id=NEW.shipment_id AND a.proposed_value->>'id'=NEW.id::text AND j->>'id'=NEW.id::text AND j->>'name'=NEW.name AND j->>'ownerKind'=NEW.owner_kind AND (j->>'ownerUserId')::uuid IS NOT DISTINCT FROM NEW.owner_user_id AND (j->>'durationDays')::integer=NEW.planned_duration_days AND (j->>'costCents')::bigint=NEW.planned_cost_cents AND (j->>'stageId')::uuid IS NOT DISTINCT FROM NEW.stage_id AND (j->>'verificationRequired')::boolean=NEW.verification_required AND NEW.status='pending' AND NEW.template_item_id IS NULL) THEN RAISE EXCEPTION 'added step not authorized'; END IF;
 RETURN NEW;
 END IF;
 END IF;
 IF TG_TABLE_NAME='shipment_step_requirements' AND TG_OP='INSERT' AND l.status='live' AND l.approved_version_id=vid THEN
 IF public.shipment_amendments_enabled() AND EXISTS(SELECT 1 FROM public.shipment_steps st JOIN public.shipment_amendment_requests a ON a.change_id=st.amendment_origin_id JOIN public.shipment_plan_changes p ON p.id=a.change_id CROSS JOIN LATERAL jsonb_array_elements(p.after_snapshot->'steps') j WHERE st.id=NEW.step_id AND a.kind='add' AND a.status='applied' AND st.status='pending' AND j->>'id'=st.id::text AND j->'requiredDocuments' ? NEW.document_type AND NEW.required) THEN RETURN NEW; END IF;
 END IF;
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
 IF NOT public.shipment_execution_enabled() OR NOT EXISTS(SELECT 1 FROM public.shipment_execution_runs WHERE shipment_id=NEW.shipment_id) OR NOT ((OLD.status='pending' AND NEW.status='skipped' AND public.shipment_amendments_enabled() AND length(btrim(coalesce(NEW.skip_reason,'')))>0 AND EXISTS(SELECT 1 FROM public.shipment_amendment_requests a JOIN public.shipment_plan_changes p ON p.id=a.change_id WHERE a.step_id=NEW.id AND a.kind='skip' AND a.status='applied' AND p.shipment_id=NEW.shipment_id) AND NOT EXISTS(SELECT 1 FROM public.shipment_expenses e WHERE e.step_id=NEW.id)) OR (OLD.status='pending' AND NEW.status='in_progress') OR (OLD.status='in_progress' AND NEW.status='done') OR (OLD.status='done' AND NEW.status='verified' AND OLD.verification_required)) THEN RAISE EXCEPTION 'invalid shipment execution transition'; END IF;
 RETURN NEW;
 END IF;
 IF NEW.status<>'pending' OR NEW.completed_by IS NOT NULL OR NEW.completed_at IS NOT NULL OR NEW.verified_by IS NOT NULL OR NEW.verified_at IS NOT NULL OR NEW.skip_reason IS NOT NULL THEN RAISE EXCEPTION 'shipment execution adapter not enabled'; END IF;
 IF NEW.stage_id IS NOT NULL THEN
   SELECT stage_no INTO n FROM shipment_stages WHERE id=NEW.stage_id;
   IF n NOT BETWEEN 1 AND 5 THEN RAISE EXCEPTION 'steps may tag only execution stages 1–5'; END IF;
 END IF;
 RETURN NEW;
END $$;
CREATE OR REPLACE FUNCTION public.shipment_execute(p_actor uuid,p_shipment uuid,p_step uuid,p_version integer,p_action text,p_evidence jsonb) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE l public.listings%ROWTYPE; sh public.shipments%ROWTYPE; st public.shipment_steps%ROWTYPE; run public.shipment_execution_runs%ROWTYPE; who text; doc record; stage integer; target numeric;
BEGIN
 IF p_action IS NULL OR p_action NOT IN ('activate','start','complete','verify') OR p_version IS NULL OR p_version<0 OR jsonb_typeof(p_evidence) IS DISTINCT FROM 'array' OR jsonb_array_length(p_evidence)>30 OR (p_action<>'complete' AND jsonb_array_length(p_evidence)>0) THEN RAISE EXCEPTION 'invalid execution command' USING ERRCODE='22023'; END IF;
 SELECT * INTO sh FROM public.shipments WHERE id=p_shipment;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT ls.* INTO l FROM public.listings ls JOIN public.listing_versions v ON v.listing_id=ls.id WHERE v.id=sh.listing_version_id FOR UPDATE OF ls;
 who:=public.shipment_actor(p_actor,l.manager_party_id);
 IF who='manager' AND public.shipment_manager_takeover(sh.id) THEN RAISE EXCEPTION 'operations takeover required' USING ERRCODE='42501'; END IF;
 IF NOT public.shipment_execution_enabled() THEN RAISE EXCEPTION 'shipment execution disabled' USING ERRCODE='55000'; END IF;
 IF l.status<>'live' OR public.shipment_written_off(sh.id) OR l.approved_version_id IS DISTINCT FROM sh.listing_version_id OR EXISTS(SELECT 1 FROM public.listing_cancellations WHERE listing_id=l.id AND status IN ('proposed','approved','executed')) THEN RAISE EXCEPTION 'listing execution unavailable'; END IF;
 SELECT funding_target_cents INTO target FROM public.listing_versions WHERE id=l.approved_version_id;
 IF public.initial_funded_capital(l.id) IS DISTINCT FROM target THEN RAISE EXCEPTION 'full funding required'; END IF;
 IF p_action='activate' THEN
 IF p_step IS NOT NULL OR p_version<>0 OR who<>'operations' THEN RAISE EXCEPTION 'operations activation required' USING ERRCODE='42501'; END IF;
 -- Reconcile actual cash across all shipments, not merely the initial deposit.
 IF (SELECT b.balance_cents FROM public.ledger_accounts a JOIN public.ledger_balances b ON b.account_id=a.id WHERE a.listing_id=l.id AND a.kind='escrow') IS DISTINCT FROM
 ((SELECT raised_cents-refunded_cents FROM public.listing_capital_summary WHERE listing_id=l.id) + (SELECT coalesce(sum(r.amount_cents),0) FROM public.shipment_sale_receipts r JOIN public.shipments s ON s.id=r.shipment_id WHERE s.listing_version_id=l.approved_version_id)
 - (SELECT coalesce(sum(p.amount_cents),0) FROM public.expense_payments p JOIN public.shipment_expenses e ON e.id=p.expense_id JOIN public.shipments s ON s.id=e.shipment_id WHERE s.listing_version_id=l.approved_version_id))
 THEN RAISE EXCEPTION 'escrow mismatch'; END IF;
 INSERT INTO public.shipment_execution_runs(shipment_id,activated_by) VALUES(sh.id,p_actor) RETURNING * INTO run;
 INSERT INTO public.shipment_stage_history(shipment_id,stage_id) SELECT sh.id,id FROM public.shipment_stages WHERE stage_no=0 ON CONFLICT DO NOTHING;
 ELSE
 SELECT * INTO run FROM public.shipment_execution_runs WHERE shipment_id=sh.id FOR UPDATE;
 IF NOT FOUND OR run.version<>p_version THEN RAISE EXCEPTION 'stale shipment version' USING ERRCODE='40001'; END IF;
 SELECT * INTO st FROM public.shipment_steps WHERE id=p_step AND shipment_id=sh.id FOR UPDATE;
 IF NOT FOUND OR NOT EXISTS(SELECT 1 FROM public.shipment_effective_steps WHERE id=p_step) THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF p_action IN ('start','complete') AND NOT (who='operations' AND public.shipment_manager_takeover(sh.id) AND EXISTS(SELECT 1 FROM public.shipment_effective_steps WHERE id=st.id AND effective_owner_kind='manager')) AND ((SELECT effective_owner_kind FROM public.shipment_effective_steps WHERE id=st.id)<>who OR (EXISTS(SELECT 1 FROM public.shipment_effective_steps WHERE id=st.id AND effective_owner_user_id IS NOT NULL AND effective_owner_user_id<>p_actor))) THEN RAISE EXCEPTION 'step owner required' USING ERRCODE='42501'; END IF;
 IF p_action='start' AND st.status='pending' THEN
 IF EXISTS(SELECT 1 FROM public.shipment_effective_steps x WHERE x.shipment_id=sh.id AND x.effective_sequence_no<(SELECT effective_sequence_no FROM public.shipment_effective_steps WHERE id=st.id) AND NOT(x.status IN ('verified','skipped') OR (x.status='done' AND NOT x.verification_required))) THEN RAISE EXCEPTION 'prior steps incomplete'; END IF;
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
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','shipment.'||p_action,'shipment',sh.id,jsonb_build_object('stepId',p_step,'version',run.version,'stage',stage,'operationsTakeover',who='operations' AND public.shipment_manager_takeover(sh.id)));
 RETURN jsonb_build_object('shipmentId',sh.id,'version',run.version,'derivedStage',stage);
END $$;
CREATE OR REPLACE FUNCTION public.shipment_execution_read(p_actor uuid,p_shipment uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE sh public.shipments%ROWTYPE; l public.listings%ROWTYPE;
BEGIN
 SELECT * INTO sh FROM public.shipments WHERE id=p_shipment;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT ls.* INTO l FROM public.listings ls JOIN public.listing_versions v ON v.listing_id=ls.id WHERE v.id=sh.listing_version_id;
 PERFORM public.shipment_actor(p_actor,l.manager_party_id);
 IF l.approved_version_id IS DISTINCT FROM sh.listing_version_id THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 RETURN jsonb_build_object('shipmentId',sh.id,'version',coalesce((SELECT version FROM public.shipment_execution_runs WHERE shipment_id=sh.id),0),'derivedStage',(SELECT derived_stage FROM public.shipment_progress WHERE shipment_id=sh.id),'effectiveCycleDays',public.shipment_effective_cycle(sh.listing_version_id),'schedule',public.shipment_schedule(sh.listing_version_id),'planRevision',public.shipment_plan_revision(sh.id),'operationsTakeover',public.shipment_manager_takeover(sh.id),'stepSchedule',public.shipment_step_schedule(sh.id),'steps',coalesce((SELECT jsonb_agg(to_jsonb(s) ORDER BY effective_sequence_no) FROM public.shipment_effective_steps s WHERE shipment_id=sh.id),'[]'::jsonb),'history',coalesce((SELECT jsonb_agg(to_jsonb(h) ORDER BY version) FROM public.shipment_execution_history h WHERE shipment_id=sh.id),'[]'::jsonb));
END $$;
-- A skipped step never incurs a planned-step expense. Existing expense/receipt/
-- contribution identities and budgets are not modified by any amendment.
CREATE OR REPLACE FUNCTION public.overrun_budget_excess(p_expense uuid) RETURNS bigint LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp AS $budget$
DECLARE e public.shipment_expenses%ROWTYPE; budget bigint; committed numeric;
BEGIN
 SELECT * INTO STRICT e FROM public.shipment_expenses WHERE id=p_expense;
 IF e.expense_kind='unplanned' THEN RETURN e.actual_amount_cents; END IF;
 IF e.expense_kind='goods' THEN SELECT expected_goods_cost_cents INTO budget FROM public.shipments WHERE id=e.shipment_id;
 ELSE SELECT effective_cost_cents INTO budget FROM public.shipment_effective_steps WHERE id=e.step_id AND shipment_id=e.shipment_id; END IF;
 IF budget IS NULL THEN RAISE EXCEPTION 'invalid expense budget'; END IF;
 SELECT coalesce(sum(x.actual_amount_cents-coalesce(o.budget_excess_cents,0)),0) INTO committed FROM public.shipment_expenses x LEFT JOIN public.expense_overrun_requests o ON o.expense_id=x.id AND o.status='executed' WHERE x.shipment_id=e.shipment_id AND x.expense_kind=e.expense_kind AND x.step_id IS NOT DISTINCT FROM e.step_id AND x.status IN ('approved','closed') AND x.id<>e.id;
 IF committed>budget THEN RAISE EXCEPTION 'existing expense budget mismatch'; END IF;
 RETURN greatest(committed+e.actual_amount_cents-budget,0)::bigint;
END $budget$;
CREATE OR REPLACE FUNCTION public.expense_propose(p_actor uuid,p_shipment uuid,p_step uuid,p_category uuid,p_kind text,p_description text,p_amount bigint,p_document uuid,p_key text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE lid uuid; manager uuid; r public.shipment_expenses%ROWTYPE; budget bigint;
BEGIN
 IF p_kind IS NULL OR p_kind NOT IN ('goods','step','unplanned') OR (p_kind='step')<>(p_step IS NOT NULL) OR p_amount IS NULL OR p_amount NOT BETWEEN 1 AND 1000000000 OR length(btrim(coalesce(p_description,''))) NOT BETWEEN 1 AND 1000 OR p_key IS NULL OR p_key !~ '^[A-Za-z0-9_.:-]{1,100}$' THEN RAISE EXCEPTION 'invalid expense' USING ERRCODE='22023'; END IF;
 lid:=public.expense_context(p_shipment);
 SELECT manager_party_id INTO manager FROM public.listings WHERE id=lid;
 PERFORM public.shipment_actor(p_actor,manager);
 SELECT * INTO r FROM public.shipment_expenses WHERE created_by=p_actor AND request_key=p_key;
 IF FOUND THEN
 IF r.shipment_id<>p_shipment OR r.step_id IS DISTINCT FROM p_step OR r.category_id IS DISTINCT FROM p_category OR r.expense_kind<>p_kind OR r.description<>btrim(p_description) OR r.actual_amount_cents<>p_amount OR r.evidence_version_id IS DISTINCT FROM p_document THEN RAISE EXCEPTION 'idempotency conflict' USING ERRCODE='40001'; END IF;
 RETURN jsonb_build_object('id',r.id,'status',r.status,'version',r.version,'replayed',true);
 END IF;
 IF NOT public.expense_evidence_valid(p_document,manager) THEN RAISE EXCEPTION 'clean expense evidence required'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.expense_categories WHERE id=p_category AND is_active) THEN RAISE EXCEPTION 'invalid category' USING ERRCODE='22023'; END IF;
 IF p_kind='goods' THEN SELECT expected_goods_cost_cents INTO budget FROM public.shipments WHERE id=p_shipment;
 ELSIF p_kind='step' THEN SELECT effective_cost_cents INTO budget FROM public.shipment_effective_steps WHERE id=p_step AND shipment_id=p_shipment;
 ELSE budget:=0; END IF;
 IF budget IS NULL THEN RAISE EXCEPTION 'invalid step' USING ERRCODE='22023'; END IF;
 INSERT INTO public.shipment_expenses(shipment_id,step_id,category_id,expense_kind,description,planned_amount_cents,actual_amount_cents,status,created_by,evidence_version_id,request_key) VALUES(p_shipment,p_step,p_category,p_kind,btrim(p_description),budget,p_amount,'proposed',p_actor,p_document,p_key) RETURNING * INTO r;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','expense.propose','shipment_expense',r.id);
 RETURN jsonb_build_object('id',r.id,'status',r.status,'version',r.version,'replayed',false);
END $$;
CREATE FUNCTION public.amendment_guard_expense() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $expense$
BEGIN
 IF NEW.step_id IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.shipment_effective_steps WHERE id=NEW.step_id AND status<>'skipped') THEN RAISE EXCEPTION 'skipped or removed step expense forbidden' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $expense$;
CREATE TRIGGER guard_skipped_step_expense BEFORE INSERT OR UPDATE ON public.shipment_expenses FOR EACH ROW EXECUTE FUNCTION public.amendment_guard_expense();
CREATE FUNCTION public.incident_guard() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $incident$
BEGIN
 IF TG_OP='DELETE' THEN RAISE EXCEPTION 'incident history immutable'; END IF;
 IF TG_OP='INSERT' THEN
 IF NEW.status<>'reported' OR NEW.version<>1 OR NEW.reviewed_by IS NOT NULL THEN RAISE EXCEPTION 'invalid incident'; END IF;
 ELSE
 IF (to_jsonb(NEW)-'status'-'version'-'reviewed_by'-'last_actor_id'-'last_action'-'decision_reason') IS DISTINCT FROM (to_jsonb(OLD)-'status'-'version'-'reviewed_by'-'last_actor_id'-'last_action'-'decision_reason') OR NEW.version<>OLD.version+1 OR NOT ((OLD.status='reported' AND NEW.status IN ('reviewed','rejected','resolved')) OR (OLD.status='reviewed' AND NEW.status='resolved')) OR (NEW.status='resolved' AND NEW.incident_kind<>'delay' AND NOT EXISTS(SELECT 1 FROM public.shipment_resolutions x WHERE x.incident_id=NEW.id AND x.status='executed' AND x.resolution_type='write_off')) THEN RAISE EXCEPTION 'invalid incident transition'; END IF;
 IF OLD.reviewed_by IS NOT NULL AND NEW.reviewed_by IS DISTINCT FROM OLD.reviewed_by THEN RAISE EXCEPTION 'incident review immutable'; END IF;
 END IF;
 RETURN NEW;
END $incident$;
CREATE TRIGGER guard_shipment_incident BEFORE INSERT OR UPDATE OR DELETE ON public.shipment_incident_reports FOR EACH ROW EXECUTE FUNCTION public.incident_guard();
CREATE FUNCTION public.incident_report(p_actor uuid,p_shipment uuid,p_kind text,p_outcome text,p_reason text,p_doc uuid,p_key text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $report$
DECLARE lid uuid; manager uuid; who text; i public.shipment_incident_reports%ROWTYPE;
BEGIN
 IF p_kind IS NULL OR p_kind NOT IN ('delay','lost','seized','rejected','unpaid') OR (p_kind='delay' AND p_outcome IS NOT NULL) OR (p_kind<>'delay' AND (p_outcome IS NULL OR p_outcome NOT IN ('write_off','resale'))) OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 OR p_key IS NULL OR p_key !~ '^[A-Za-z0-9_.:-]{1,100}$' THEN RAISE EXCEPTION 'invalid incident' USING ERRCODE='22023'; END IF;
 lid:=public.expense_context(p_shipment);
 SELECT manager_party_id INTO manager FROM public.listings WHERE id=lid;
 who:=public.shipment_actor(p_actor,manager);
 IF p_kind<>'delay' AND who<>'operations' THEN RAISE EXCEPTION 'operations required' USING ERRCODE='42501'; END IF;
 SELECT * INTO i FROM public.shipment_incident_reports WHERE requested_by=p_actor AND request_key=p_key;
 IF FOUND THEN
 IF i.shipment_id<>p_shipment OR i.incident_kind<>p_kind OR i.proposed_outcome IS DISTINCT FROM p_outcome OR i.reason<>btrim(p_reason) OR i.evidence_version_id IS DISTINCT FROM p_doc THEN RAISE EXCEPTION 'incident idempotency conflict' USING ERRCODE='40001'; END IF;
 RETURN jsonb_build_object('id',i.id,'status',i.status,'version',i.version,'replayed',true);
 END IF;
 IF EXISTS(SELECT 1 FROM public.settlements WHERE listing_id=lid) THEN RAISE EXCEPTION 'settlement exists' USING ERRCODE='40001'; END IF;
 PERFORM public.sale_evidence_check(p_shipment,p_doc,'incident_evidence');
 INSERT INTO public.shipment_incident_reports(shipment_id,incident_kind,proposed_outcome,reason,evidence_version_id,requested_by,request_key) VALUES(p_shipment,p_kind,p_outcome,btrim(p_reason),p_doc,p_actor,p_key) RETURNING * INTO i;
 INSERT INTO public.shipment_change_events(incident_id,actor_id,action,version,reason) VALUES(i.id,p_actor,'report',1,btrim(p_reason));
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','incident.report','shipment_incident',i.id);
 RETURN jsonb_build_object('id',i.id,'status',i.status,'version',i.version,'replayed',false);
END $report$;
CREATE FUNCTION public.incident_decide(p_actor uuid,p_id uuid,p_version integer,p_action text,p_reason text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $decision$
DECLARE i public.shipment_incident_reports%ROWTYPE; lid uuid;
BEGIN
 IF p_action IS NULL OR p_action NOT IN ('review','reject','resolve') OR p_version IS NULL OR p_version<1 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid incident decision' USING ERRCODE='22023'; END IF;
 SELECT * INTO i FROM public.shipment_incident_reports WHERE id=p_id;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 lid:=public.expense_context(i.shipment_id);
 IF NOT public.amendment_reviewer(p_actor,i.shipment_id) THEN PERFORM public.treasury_require_permission(p_actor); END IF;
 SELECT * INTO i FROM public.shipment_incident_reports WHERE id=p_id FOR UPDATE;
 IF i.requested_by=p_actor THEN RAISE EXCEPTION 'independent incident reviewer required' USING ERRCODE='42501'; END IF;
 IF i.version=p_version+1 AND i.last_actor_id=p_actor AND i.last_action=p_action AND i.decision_reason=btrim(p_reason) THEN RETURN jsonb_build_object('id',i.id,'status',i.status,'version',i.version,'replayed',true); END IF;
 IF i.version<>p_version OR NOT ((i.status='reported' AND p_action IN ('review','reject','resolve')) OR (i.status='reviewed' AND p_action='resolve')) THEN RAISE EXCEPTION 'stale incident' USING ERRCODE='40001'; END IF;
 IF p_action='resolve' AND i.incident_kind<>'delay' THEN RAISE EXCEPTION 'financial incident requires dedicated resolution workflow' USING ERRCODE='23514'; END IF;
 IF p_action<>'reject' THEN PERFORM public.sale_evidence_check(i.shipment_id,i.evidence_version_id,'incident_evidence'); END IF;
 UPDATE public.shipment_incident_reports SET status=CASE p_action WHEN 'review' THEN 'reviewed' WHEN 'resolve' THEN 'resolved' ELSE 'rejected' END,reviewed_by=coalesce(reviewed_by,p_actor),version=version+1,last_actor_id=p_actor,last_action=p_action,decision_reason=btrim(p_reason) WHERE id=p_id RETURNING * INTO i;
 INSERT INTO public.shipment_change_events(incident_id,actor_id,action,version,reason) VALUES(i.id,p_actor,p_action,i.version,btrim(p_reason));
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','incident.'||p_action,'shipment_incident',i.id);
 RETURN jsonb_build_object('id',i.id,'status',i.status,'version',i.version,'financialExecutionAuthorized',false,'replayed',false);
END $decision$;
CREATE OR REPLACE FUNCTION public.expense_context(p_shipment uuid) RETURNS uuid LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE l public.listings%ROWTYPE; v uuid;
BEGIN
 SELECT ls.* INTO l FROM public.shipments sh JOIN public.listing_versions lv ON lv.id=sh.listing_version_id JOIN public.listings ls ON ls.id=lv.listing_id WHERE sh.id=p_shipment FOR UPDATE OF ls;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT listing_version_id INTO v FROM public.shipments WHERE id=p_shipment;
 IF l.status<>'live' OR public.shipment_written_off(p_shipment) OR l.approved_version_id IS DISTINCT FROM v OR NOT EXISTS(SELECT 1 FROM public.shipment_execution_runs WHERE shipment_id=p_shipment) OR EXISTS(SELECT 1 FROM public.listing_cancellations WHERE listing_id=l.id AND status IN ('proposed','approved','executed')) THEN RAISE EXCEPTION 'shipment unavailable'; END IF;
 RETURN l.id;
END $$;
CREATE FUNCTION public.zero_writeoff_validate(p_shipment uuid,p_incident uuid,p_actor uuid) RETURNS void LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $validate$
DECLARE i public.shipment_incident_reports%ROWTYPE; lid uuid;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF NOT public.shipment_zero_writeoff_enabled() OR NOT public.shipment_amendments_enabled() OR NOT public.shipment_execution_enabled() OR NOT public.internal_funding_enabled() THEN RAISE EXCEPTION 'writeoff execution disabled' USING ERRCODE='55000'; END IF;
 lid:=public.expense_context(p_shipment);
 SELECT * INTO i FROM public.shipment_incident_reports WHERE id=p_incident AND shipment_id=p_shipment AND proposed_outcome='write_off' AND status='reviewed' FOR UPDATE;
 IF NOT FOUND OR i.requested_by=p_actor OR i.reviewed_by IS NULL OR i.requested_by=i.reviewed_by THEN RAISE EXCEPTION 'independently reviewed writeoff required' USING ERRCODE='42501'; END IF;
 IF NOT public.amendment_reviewer(i.reviewed_by,p_shipment) THEN PERFORM public.treasury_require_permission(i.reviewed_by); END IF;
 PERFORM public.amendment_financial_policy((SELECT approved_version_id FROM public.listings WHERE id=lid));
 PERFORM public.sale_evidence_check(p_shipment,i.evidence_version_id,'incident_evidence');
 IF EXISTS(SELECT 1 FROM public.shipment_sale_receipts WHERE shipment_id=p_shipment) OR EXISTS(SELECT 1 FROM public.shipment_receipt_requests q JOIN public.shipment_sales z ON z.id=q.sale_id WHERE z.shipment_id=p_shipment AND q.status IN ('pending','returned')) OR EXISTS(SELECT 1 FROM public.shipment_sales WHERE shipment_id=p_shipment AND status IN ('draft','proposed','returned')) OR EXISTS(SELECT 1 FROM public.shipment_expenses WHERE shipment_id=p_shipment AND status NOT IN ('closed','rejected','cancelled')) OR EXISTS(SELECT 1 FROM public.sale_proceeds_utilizations u JOIN public.shipment_expenses e ON e.id=u.target_expense_id WHERE e.shipment_id=p_shipment AND u.status IN ('proposed','approved')) OR EXISTS(SELECT 1 FROM public.expense_overrun_requests o JOIN public.shipment_expenses e ON e.id=o.expense_id WHERE e.shipment_id=p_shipment AND o.status IN ('proposed','approved')) OR EXISTS(SELECT 1 FROM public.shipment_amendment_requests a JOIN public.shipment_plan_changes p ON p.id=a.change_id WHERE p.shipment_id=p_shipment AND a.status IN ('proposed','reviewed')) OR EXISTS(SELECT 1 FROM public.shipment_incident_reports x WHERE x.shipment_id=p_shipment AND x.id<>i.id AND x.status IN ('reported','reviewed')) THEN RAISE EXCEPTION 'writeoff has unresolved financial or operational commitments' USING ERRCODE='23514'; END IF;
 PERFORM public.amendment_check_cash(lid);
END $validate$;
CREATE FUNCTION public.shipment_resolution_guard() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $guard$
BEGIN
 IF TG_OP IN ('UPDATE','DELETE') THEN RAISE EXCEPTION 'shipment resolution history immutable'; END IF;
 IF NEW.status='proposed' AND NEW.incident_id IS NULL AND NEW.executed_by IS NULL AND NEW.executed_at IS NULL THEN RETURN NEW; END IF;
 IF NEW.status<>'executed' OR NEW.resolution_type<>'write_off' OR NEW.incident_id IS NULL OR NEW.executed_by IS NULL OR NEW.executed_at IS NULL OR length(btrim(coalesce(NEW.execution_reason,''))) NOT BETWEEN 1 AND 1000 OR NOT EXISTS(SELECT 1 FROM public.shipment_incident_reports i WHERE i.id=NEW.incident_id AND i.requested_by=NEW.requested_by AND i.reason=NEW.reason) THEN RAISE EXCEPTION 'typed zero writeoff required'; END IF;
 PERFORM public.zero_writeoff_validate(NEW.shipment_id,NEW.incident_id,NEW.executed_by);
 RETURN NEW;
END $guard$;
DROP TRIGGER gate_shipment_resolutions ON public.shipment_resolutions;
CREATE TRIGGER gate_shipment_resolutions BEFORE INSERT OR UPDATE OR DELETE ON public.shipment_resolutions FOR EACH ROW EXECUTE FUNCTION public.shipment_resolution_guard();
ALTER TABLE public.shipment_resolutions ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.shipment_resolutions FROM PUBLIC;
CREATE FUNCTION public.incident_execute_zero_writeoff(p_actor uuid,p_id uuid,p_version integer,p_reason text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $execute$
DECLARE i public.shipment_incident_reports%ROWTYPE; x public.shipment_resolutions%ROWTYPE; lid uuid;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_version IS NULL OR p_version<1 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid writeoff execution' USING ERRCODE='22023'; END IF;
 SELECT * INTO i FROM public.shipment_incident_reports WHERE id=p_id;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT l.id INTO lid FROM public.shipments sh JOIN public.listings l ON l.approved_version_id=sh.listing_version_id WHERE sh.id=i.shipment_id FOR UPDATE OF l;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO i FROM public.shipment_incident_reports WHERE id=p_id FOR UPDATE;
 IF p_actor=i.requested_by THEN RAISE EXCEPTION 'independent writeoff required' USING ERRCODE='42501'; END IF;
 IF i.status='resolved' AND i.version=p_version+1 AND i.last_actor_id=p_actor AND i.last_action='execute_zero_writeoff' AND i.decision_reason=btrim(p_reason) THEN
 SELECT * INTO STRICT x FROM public.shipment_resolutions WHERE incident_id=i.id AND status='executed';
 RETURN jsonb_build_object('id',i.id,'resolutionId',x.id,'status',i.status,'version',i.version,'receivedCents','0','replayed',true);
 END IF;
 IF i.status<>'reviewed' OR i.version<>p_version OR i.proposed_outcome<>'write_off' THEN RAISE EXCEPTION 'stale or unsupported writeoff request' USING ERRCODE='40001'; END IF;
 PERFORM public.zero_writeoff_validate(i.shipment_id,i.id,p_actor);
 INSERT INTO public.shipment_resolutions(shipment_id,resolution_type,reason,requested_by,status,incident_id,executed_by,executed_at,execution_reason) VALUES(i.shipment_id,'write_off',i.reason,i.requested_by,'executed',i.id,p_actor,now(),btrim(p_reason)) RETURNING * INTO x;
 UPDATE public.shipment_incident_reports SET status='resolved',version=version+1,last_actor_id=p_actor,last_action='execute_zero_writeoff',decision_reason=btrim(p_reason) WHERE id=i.id RETURNING * INTO i;
 INSERT INTO public.shipment_stage_history(shipment_id,stage_id) SELECT i.shipment_id,id FROM public.shipment_stages WHERE stage_no=5 ON CONFLICT DO NOTHING;
 INSERT INTO public.shipment_change_events(incident_id,actor_id,action,version,reason) VALUES(i.id,p_actor,'execute_zero_writeoff',i.version,btrim(p_reason));
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','incident.zero_writeoff','shipment_incident',i.id,jsonb_build_object('resolutionId',x.id,'receivedCents','0'));
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,payload) VALUES('shipment.zero_writeoff','shipment',i.shipment_id,'zero-writeoff:'||x.id,jsonb_build_object('resolutionId',x.id,'receivedCents','0'));
 RETURN jsonb_build_object('id',i.id,'resolutionId',x.id,'status',i.status,'version',i.version,'receivedCents','0','replayed',false);
END $execute$;
CREATE FUNCTION public.amendment_read(p_actor uuid,p_shipment uuid,p_offset integer) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $read$
DECLARE sh public.shipments%ROWTYPE; changes jsonb; incidents jsonb;
BEGIN
 PERFORM public.amendment_read_actor(p_actor,p_shipment);
 SELECT * INTO STRICT sh FROM public.shipments WHERE id=p_shipment;
 IF p_offset IS NULL OR p_offset NOT BETWEEN 0 AND 100000 THEN RAISE EXCEPTION 'invalid offset' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY x.created_at DESC,x.id DESC),'[]') INTO changes FROM (SELECT p.id,p.reason,p.before_snapshot,p.after_snapshot,p.changes_cost,p.created_at,a.kind,a.status,a.version,a.base_revision,a.applied_revision,a.evidence_version_id,a.reviewer_id,a.finance_id,a.decision_reason FROM public.shipment_plan_changes p JOIN public.shipment_amendment_requests a ON a.change_id=p.id WHERE p.shipment_id=p_shipment ORDER BY p.created_at DESC,p.id DESC OFFSET p_offset LIMIT 101) x;
 SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY x.created_at DESC,x.id DESC),'[]') INTO incidents FROM (SELECT id,incident_kind,proposed_outcome,reason,evidence_version_id,status,version,created_at,decision_reason FROM public.shipment_incident_reports WHERE shipment_id=p_shipment ORDER BY created_at DESC,id DESC OFFSET p_offset LIMIT 101) x;
 RETURN jsonb_build_object('shipmentId',p_shipment,'planRevision',public.shipment_plan_revision(p_shipment),'effectiveCycleDays',public.shipment_effective_cycle(sh.listing_version_id),'schedule',public.shipment_schedule(sh.listing_version_id),'operationsTakeover',public.shipment_manager_takeover(p_shipment),'stepSchedule',public.shipment_step_schedule(p_shipment),'effectivePlan',public.amendment_snapshot(p_shipment),'items',CASE WHEN jsonb_array_length(changes)>100 THEN changes-100 ELSE changes END,'hasMore',jsonb_array_length(changes)>100,'incidents',CASE WHEN jsonb_array_length(incidents)>100 THEN incidents-100 ELSE incidents END,'incidentsHasMore',jsonb_array_length(incidents)>100,'executionEnabled',public.shipment_amendments_enabled() AND public.shipment_execution_enabled());
END $read$;
CREATE OR REPLACE FUNCTION public.sale_collection_projection(p_shipment uuid) RETURNS jsonb LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT CASE WHEN public.shipment_written_off(p_shipment) THEN jsonb_build_object('collectionStatus','written_off','receivedCents','0','collectionClosed',true) ELSE coalesce((SELECT jsonb_build_object('expectedSaleCents',sh.expected_sale_cents::text,'invoiceAmountCents',s.amount_cents::text,'receivedCents',r.total::text,'approvedShortfallCents',f.total::text,'outstandingCents',greatest(s.amount_cents-r.total-f.total,0)::text,'collectionStatus',CASE WHEN f.total>0 THEN 'closed_with_shortfall' WHEN r.total=s.amount_cents THEN 'fully_paid' WHEN EXISTS(SELECT 1 FROM public.shipment_sale_shortfalls q WHERE q.sale_id=s.id AND q.status='proposed') THEN 'shortfall_under_review' WHEN r.total>0 THEN 'partially_paid' ELSE 'awaiting_payment' END,'collectionClosed',r.total+f.total=s.amount_cents AND NOT EXISTS(SELECT 1 FROM public.shipment_receipt_requests q WHERE q.sale_id=s.id AND q.status IN ('pending','returned')))
 FROM public.shipment_sales s JOIN public.shipments sh ON sh.id=s.shipment_id CROSS JOIN LATERAL(SELECT coalesce(sum(amount_cents),0) total FROM public.shipment_sale_receipts WHERE sale_id=s.id) r CROSS JOIN LATERAL(SELECT coalesce(sum(amount_cents),0) total FROM public.shipment_sale_shortfalls WHERE sale_id=s.id AND status='approved') f WHERE s.shipment_id=p_shipment AND s.sale_kind='original' AND s.status='confirmed'),jsonb_build_object('collectionStatus','awaiting_sale','collectionClosed',false)) END
$$;
CREATE OR REPLACE FUNCTION public.sale_listing_reconciliation(p_actor uuid,p_listing uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE l public.listings%ROWTYPE; cap numeric; receipts numeric; expenses numeric; refunds numeric; actual numeric; expected numeric; items jsonb; blockers text[]:=ARRAY[]::text[];
BEGIN
 SELECT * INTO l FROM public.listings WHERE id=p_listing AND approved_version_id IS NOT NULL FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF public.treasury_staff(p_actor) THEN PERFORM public.treasury_require_permission(p_actor); ELSIF public.shipment_actor(p_actor,l.manager_party_id)<>'operations' THEN RAISE EXCEPTION 'staff required' USING ERRCODE='42501'; END IF;
 SELECT raised_cents,refunded_cents INTO cap,refunds FROM public.listing_capital_summary WHERE listing_id=p_listing;
 SELECT paid_expense_cents,received_sale_cents INTO expenses,receipts FROM public.listing_trade_finance_summary WHERE listing_version_id=l.approved_version_id;
 SELECT b.balance_cents INTO actual FROM public.ledger_accounts a JOIN public.ledger_balances b ON b.account_id=a.id WHERE a.listing_id=p_listing AND a.kind='escrow';
 expected:=cap+receipts-expenses-refunds;
 SELECT coalesce(jsonb_agg(jsonb_build_object('shipmentId',sh.id,'operationalStage',coalesce(sp.derived_stage,0),'collection',public.sale_collection_projection(sh.id)) ORDER BY sh.shipment_number),'[]'::jsonb) INTO items FROM public.shipments sh LEFT JOIN public.shipment_progress sp ON sp.shipment_id=sh.id WHERE sh.listing_version_id=l.approved_version_id;
 IF l.status<>'live' THEN blockers:=array_append(blockers,'listing_not_live'); END IF;
 IF actual IS DISTINCT FROM expected THEN blockers:=array_append(blockers,'escrow_mismatch'); END IF;
 IF EXISTS(SELECT 1 FROM public.shipments sh LEFT JOIN public.shipment_progress sp ON sp.shipment_id=sh.id WHERE sh.listing_version_id=l.approved_version_id AND (coalesce(sp.derived_stage,0)<>5 OR (public.sale_collection_projection(sh.id)->>'collectionClosed') IS DISTINCT FROM 'true')) THEN blockers:=array_append(blockers,'shipment_or_collection_open'); END IF;
 IF EXISTS(SELECT 1 FROM public.shipment_expenses e JOIN public.shipments sh ON sh.id=e.shipment_id WHERE sh.listing_version_id=l.approved_version_id AND e.status IN ('proposed','approved')) THEN blockers:=array_append(blockers,'unresolved_expense'); END IF;
 IF EXISTS(SELECT 1 FROM public.listing_cancellations WHERE listing_id=p_listing AND status IN ('proposed','approved','executed')) THEN blockers:=array_append(blockers,'cancellation_pending_or_executed'); END IF;
 IF EXISTS(SELECT 1 FROM public.sale_payment_exceptions e JOIN public.shipment_receipt_requests q ON q.id=e.request_id JOIN public.shipment_sales z ON z.id=e.sale_id JOIN public.shipments sh ON sh.id=z.shipment_id WHERE sh.listing_version_id=l.approved_version_id AND q.status<>'rejected') THEN blockers:=array_append(blockers,'payment_reconciliation_open'); END IF;
 IF EXISTS(SELECT 1 FROM public.shipment_incident_reports i JOIN public.shipments sh ON sh.id=i.shipment_id WHERE sh.listing_version_id=l.approved_version_id AND i.status IN ('reported','reviewed')) THEN blockers:=array_append(blockers,'shipment_incident_open'); END IF;
 IF EXISTS(SELECT 1 FROM public.shipment_amendment_requests a JOIN public.shipment_plan_changes p ON p.id=a.change_id JOIN public.shipments sh ON sh.id=p.shipment_id WHERE sh.listing_version_id=l.approved_version_id AND a.status IN ('proposed','reviewed')) THEN blockers:=array_append(blockers,'shipment_amendment_open'); END IF;
 IF EXISTS(SELECT 1 FROM public.settlements WHERE listing_id=p_listing) THEN blockers:=array_append(blockers,'settlement_already_exists'); END IF;
 RETURN jsonb_build_object('listingId',p_listing,'capitalCents',cap::text,'refundCents',refunds::text,'receivedCents',receipts::text,'paidExpenseCents',expenses::text,'expectedEscrowCents',expected::text,'actualEscrowCents',actual::text,'reconciliationStatus',CASE WHEN l.status='completed' THEN 'post_settlement_not_supported' WHEN actual=expected THEN 'matched' ELSE 'mismatch' END,'shipments',items,'preconditionsSatisfied',cardinality(blockers)=0,'blockers',to_jsonb(blockers),'settlementAuthorized',false);
END $$;
CREATE OR REPLACE FUNCTION public.investor_listing_progress(p_actor uuid,p_listing uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE v_id uuid; p_id uuid; result jsonb;
BEGIN
 SELECT p.id INTO p_id FROM public.parties p JOIN public.users u ON u.id=p.user_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer';
 IF NOT FOUND THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 SELECT l.approved_version_id INTO v_id FROM public.listings l WHERE l.id=p_listing AND (
 EXISTS(SELECT 1 FROM public.contributions c WHERE c.listing_id=l.id AND c.party_id=p_id AND c.source='investor')
 OR (l.status='live' AND EXISTS(SELECT 1 FROM public.parties p JOIN public.party_roles r ON r.party_id=p.id WHERE p.id=p_id AND p.status='active' AND p.kyc_status='approved' AND r.role_code='investor' AND r.status='active' AND NOT EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('investment_block','account_suspension') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL) AND NOT EXISTS(SELECT 1 FROM public.country_restrictions x WHERE x.country_id=p.residence_country_id AND x.restriction_type IN ('investment','all') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.revoked_at IS NULL))));
 IF v_id IS NULL THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT jsonb_build_object('listingId',p_listing,'expectedCostCents',v.funding_target_cents::text,'expectedSaleCents',v.expected_sale_cents::text,'originalCycleDays',v.cycle_days,'effectiveCycleDays',public.shipment_effective_cycle(v.id),'schedule',public.shipment_schedule(v.id),'paidExpenseCents',f.paid_expense_cents::text,'receivedSaleCents',f.received_sale_cents::text,'stage',coalesce(lp.derived_stage,0),'shipments',coalesce((SELECT jsonb_agg(jsonb_build_object('number',sh.shipment_number,'name',sh.name,'plannedStartDays',sh.planned_start_days,'collection',public.sale_collection_projection(sh.id),'stage',coalesce(sp.derived_stage,0),'milestones',coalesce((SELECT jsonb_agg(jsonb_build_object('stage',st.stage_no,'recordedAt',h.created_at) ORDER BY st.stage_no) FROM public.shipment_stage_history h JOIN public.shipment_stages st ON st.id=h.stage_id WHERE h.shipment_id=sh.id),'[]'::jsonb)) ORDER BY sh.shipment_number) FROM public.shipments sh LEFT JOIN public.shipment_progress sp ON sp.shipment_id=sh.id WHERE sh.listing_version_id=v.id),'[]'::jsonb)) INTO result FROM public.listing_versions v JOIN public.listing_trade_finance_summary f ON f.listing_version_id=v.id LEFT JOIN public.listing_progress lp ON lp.listing_version_id=v.id WHERE v.id=v_id;
 RETURN result;
END $$;
REVOKE ALL ON FUNCTION public.shipment_zero_writeoff_enabled(),public.shipment_written_off(uuid),public.zero_writeoff_validate(uuid,uuid,uuid),public.shipment_resolution_guard(),public.incident_execute_zero_writeoff(uuid,uuid,integer,text),public.shipment_amendments_enabled(),public.amendment_context(uuid),public.amendment_check_cash(uuid),public.amendment_financial_policy(uuid),public.amendment_assignee_valid(uuid,text,uuid),public.amendment_reviewer(uuid,uuid),public.amendment_read_actor(uuid,uuid),public.shipment_plan_revision(uuid),public.shipment_effective_cycle(uuid),public.shipment_schedule(uuid),public.shipment_manager_takeover(uuid),public.shipment_step_schedule(uuid),public.amendment_snapshot(uuid),public.amendment_after(uuid,uuid,text,jsonb),public.amendment_guard(),public.amendment_propose(uuid,uuid,uuid,integer,integer,text,jsonb,text,uuid,text),public.amendment_decide(uuid,uuid,integer,text,text),public.amendment_guard_expense(),public.incident_guard(),public.incident_report(uuid,uuid,text,text,text,uuid,text),public.incident_decide(uuid,uuid,integer,text,text),public.amendment_read(uuid,uuid,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.incident_execute_zero_writeoff(uuid,uuid,integer,text),public.amendment_propose(uuid,uuid,uuid,integer,integer,text,jsonb,text,uuid,text),public.amendment_decide(uuid,uuid,integer,text,text),public.incident_report(uuid,uuid,text,text,text,uuid,text),public.incident_decide(uuid,uuid,integer,text,text),public.amendment_read(uuid,uuid,integer) TO shehnat_api_trade;

-- Nonposting preparation only. Recheck identity, compliance and policy at eventual execution.
CREATE FUNCTION public.incident_resale_preflight(p_actor uuid,p_id uuid,p_version integer,p_buyer uuid,p_name text,p_country uuid,p_amount bigint,p_doc uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $resale$
DECLARE i public.shipment_incident_reports%ROWTYPE; lid uuid; l public.listings%ROWTYPE; buyer_name text; shareholder boolean;
BEGIN
 IF p_version IS NULL OR p_version<1 OR p_country IS NULL OR p_amount IS NULL OR p_amount NOT BETWEEN 1 AND 999999999999 OR p_doc IS NULL
 OR (p_buyer IS NULL AND length(btrim(coalesce(p_name,''))) NOT BETWEEN 1 AND 200)
 OR (p_buyer IS NOT NULL AND p_name IS NOT NULL) THEN RAISE EXCEPTION 'invalid resale preflight' USING ERRCODE='22023'; END IF;
 SELECT * INTO i FROM public.shipment_incident_reports WHERE id=p_id;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 lid:=public.amendment_context(i.shipment_id);
 SELECT * INTO STRICT l FROM public.listings WHERE id=lid;
 IF public.shipment_actor(p_actor,l.manager_party_id)<>'operations' THEN RAISE EXCEPTION 'operations required' USING ERRCODE='42501'; END IF;
 SELECT * INTO STRICT i FROM public.shipment_incident_reports WHERE id=p_id FOR SHARE;
 IF i.version<>p_version OR i.proposed_outcome IS DISTINCT FROM 'resale' OR i.status NOT IN ('reported','reviewed') THEN RAISE EXCEPTION 'stale or unsupported resale' USING ERRCODE='40001'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.countries WHERE id=p_country AND is_active)
 OR EXISTS(SELECT 1 FROM public.country_restrictions c WHERE c.country_id=p_country AND c.restriction_type IN ('shipment_destination','all') AND c.effective_from<=now() AND (c.effective_to IS NULL OR c.effective_to>now()) AND c.revoked_at IS NULL)
 THEN RAISE EXCEPTION 'restricted resale destination' USING ERRCODE='23514'; END IF;
 IF p_buyer IS NOT NULL THEN
 SELECT display_name INTO buyer_name FROM public.parties WHERE id=p_buyer;
 IF NOT FOUND THEN RAISE EXCEPTION 'unknown resale buyer' USING ERRCODE='23514'; END IF;
 ELSE buyer_name:=btrim(p_name); END IF;
 IF EXISTS(SELECT 1 FROM public.listing_parties b LEFT JOIN public.parties p ON p.id=b.party_id WHERE b.listing_version_id=l.approved_version_id AND b.role_code='buyer' AND
 ((p_buyer IS NOT NULL AND b.party_id=p_buyer) OR lower(btrim(coalesce(p.display_name,b.counterparty_name)))=lower(btrim(buyer_name))))
 THEN RAISE EXCEPTION 'replacement buyer required' USING ERRCODE='23514'; END IF;
 PERFORM public.sale_evidence_check(i.shipment_id,p_doc,'sale_invoice');
 shareholder:=EXISTS(SELECT 1 FROM public.party_roles r WHERE r.party_id=p_buyer AND r.role_code='shareholder' AND r.status IN ('active','suspended'));
 RETURN jsonb_build_object('incidentId',i.id,'version',i.version,'amountCents',p_amount::text,'countryScreenPassed',true,'saleEvidenceChecked',true,
 'knownShareholderBuyer',shareholder,'ownerReviewRequired',shareholder,'marketPriceReviewRequired',shareholder,
 'buyerIdentityVerificationRequired',true,'financialExecutionAuthorized',false);
END $resale$;
REVOKE ALL ON FUNCTION public.incident_resale_preflight(uuid,uuid,integer,uuid,text,uuid,bigint,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.incident_resale_preflight(uuid,uuid,integer,uuid,text,uuid,bigint,uuid) TO shehnat_api_trade;

COMMIT;
