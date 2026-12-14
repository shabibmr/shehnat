BEGIN;
-- CFG-01/02/08 restricted database foundation. Owner-approved candidate migration 184, PR #121.
-- Validate through database/validate.sh on disposable PostgreSQL 17/18 only.
-- No publication, rule activation, live execution or bootstrap. Restricted proposal and history only.
SET LOCAL search_path=pg_catalog,public,pg_temp;

CREATE TABLE public.configuration_rule_proposals (
 id uuid PRIMARY KEY DEFAULT uuidv7(),
 request_id uuid NOT NULL,
 proposer_id uuid NOT NULL REFERENCES public.users(id) ON DELETE RESTRICT,
 base_rule_id uuid NOT NULL REFERENCES public.financial_rule_versions(id) ON DELETE RESTRICT,
 base_rule_revision integer NOT NULL CHECK(base_rule_revision>0),
 base_calculation_version text NOT NULL,
 base_parameters jsonb NOT NULL CHECK(jsonb_typeof(base_parameters)='object'),
 changes jsonb NOT NULL CHECK(jsonb_typeof(changes)='object' AND changes<>'{}'::jsonb),
 proposed_parameters jsonb NOT NULL CHECK(jsonb_typeof(proposed_parameters)='object' AND proposed_parameters<>base_parameters),
 reason text NOT NULL CHECK(length(btrim(reason)) BETWEEN 1 AND 1000),
 supersedes_id uuid UNIQUE REFERENCES public.configuration_rule_proposals(id) ON DELETE RESTRICT,
 revision integer NOT NULL CHECK(revision>0),
 created_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(proposer_id,request_id),
 CHECK((supersedes_id IS NULL)=(revision=1))
);
CREATE TABLE public.configuration_rule_reviews (
 id uuid PRIMARY KEY DEFAULT uuidv7(),
 request_id uuid NOT NULL,
 proposal_id uuid NOT NULL UNIQUE REFERENCES public.configuration_rule_proposals(id) ON DELETE RESTRICT,
 reviewer_id uuid NOT NULL REFERENCES public.users(id) ON DELETE RESTRICT,
 proposal_revision integer NOT NULL CHECK(proposal_revision>0),
 decision text NOT NULL CHECK(decision IN ('approve','reject','return')),
 reason text NOT NULL CHECK(length(btrim(reason)) BETWEEN 1 AND 1000),
 created_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(reviewer_id,request_id)
);
ALTER TABLE public.configuration_rule_proposals ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.configuration_rule_reviews ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.configuration_rule_proposals,public.configuration_rule_reviews FROM PUBLIC,shehnat_api_staff_review;
CREATE FUNCTION public.configuration_evidence_immutable() RETURNS trigger LANGUAGE plpgsql
SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 RAISE EXCEPTION 'configuration evidence is immutable' USING ERRCODE='55000';
END $$;
CREATE TRIGGER configuration_proposal_immutable BEFORE UPDATE OR DELETE ON public.configuration_rule_proposals FOR EACH ROW EXECUTE FUNCTION public.configuration_evidence_immutable();
CREATE TRIGGER configuration_review_immutable BEFORE UPDATE OR DELETE ON public.configuration_rule_reviews FOR EACH ROW EXECUTE FUNCTION public.configuration_evidence_immutable();
CREATE TRIGGER configuration_proposal_no_truncate BEFORE TRUNCATE ON public.configuration_rule_proposals FOR EACH STATEMENT EXECUTE FUNCTION public.configuration_evidence_immutable();
CREATE TRIGGER configuration_review_no_truncate BEFORE TRUNCATE ON public.configuration_rule_reviews FOR EACH STATEMENT EXECUTE FUNCTION public.configuration_evidence_immutable();

-- Existing owner/settings.manage permission is the narrow candidate authority.
-- Review remains ungranted: final independent reviewer role and activation policy require reconciliation.
CREATE FUNCTION public.configuration_candidate_owner(p_actor uuid) RETURNS void LANGUAGE plpgsql
SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 PERFORM 1 FROM public.users u
 JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL
 JOIN public.roles r ON r.id=ur.role_id AND r.is_active AND r.code='owner'
 JOIN public.role_permissions rp ON rp.role_id=r.id
 JOIN public.permissions pm ON pm.id=rp.permission_id AND pm.code='settings.manage'
 WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff'
 FOR SHARE OF u,ur,r,rp,pm;
 IF NOT FOUND THEN RAISE EXCEPTION 'configuration owner required' USING ERRCODE='42501'; END IF;
END $$;

-- Match the exact persisted consumer contract in 063, not a new financial policy.
CREATE FUNCTION public.configuration_candidate_settings(p_parameters jsonb) RETURNS jsonb LANGUAGE plpgsql IMMUTABLE
SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE share_bps integer; stand_bps integer;
BEGIN
 IF jsonb_typeof(p_parameters) IS DISTINCT FROM 'object'
 OR jsonb_typeof(p_parameters->'shareholderShareBps') IS DISTINCT FROM 'number'
 OR coalesce(p_parameters->>'shareholderShareBps','') !~ '^(0|[1-9][0-9]{0,4})$'
 OR jsonb_typeof(p_parameters->'waiverStandInBps') IS DISTINCT FROM 'number'
 OR coalesce(p_parameters->>'waiverStandInBps','') !~ '^[1-9][0-9]{0,4}$' THEN
  RAISE EXCEPTION 'configuration parameters unavailable or invalid' USING ERRCODE='22023';
 END IF;
 share_bps:=(p_parameters->>'shareholderShareBps')::integer;
 stand_bps:=(p_parameters->>'waiverStandInBps')::integer;
 IF share_bps NOT BETWEEN 0 AND 10000 OR stand_bps NOT BETWEEN 1 AND 10000 THEN
  RAISE EXCEPTION 'configuration percentage out of range' USING ERRCODE='22023';
 END IF;
 RETURN jsonb_build_object('shareholderShareBps',share_bps,'waiverStandInBps',stand_bps,'reserveShareBps',10000-share_bps);
END $$;

-- Conservative candidate lock, not a scalable publication protocol. Caller holds SHARE
-- on financial_rule_versions so simultaneous inserts/retirements cannot race this read.
CREATE FUNCTION public.configuration_candidate_base(p_id uuid,p_revision integer) RETURNS public.financial_rule_versions LANGUAGE plpgsql
SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE base_row public.financial_rule_versions%ROWTYPE; n bigint; v_as_of timestamptz;
BEGIN
 -- Caller has already acquired the rule-table lock. Capture one fresh instant
 -- after waiting, and use it for both uniqueness and identity checks.
 v_as_of:=clock_timestamp();
 SELECT count(*) INTO n FROM public.financial_rule_versions r
 WHERE r.code='listing_settlement' AND r.status='approved' AND r.effective_from<=v_as_of
 AND (r.effective_to IS NULL OR r.effective_to>v_as_of);
 IF n<>1 THEN RAISE EXCEPTION 'unique effective approved rule required' USING ERRCODE='40001'; END IF;
 SELECT * INTO base_row FROM public.financial_rule_versions r
 WHERE r.id=p_id AND r.revision=p_revision AND r.code='listing_settlement' AND r.status='approved'
 AND r.effective_from<=v_as_of AND (r.effective_to IS NULL OR r.effective_to>v_as_of);
 IF NOT FOUND THEN RAISE EXCEPTION 'stale rule baseline' USING ERRCODE='40001'; END IF;
 PERFORM public.configuration_candidate_settings(base_row.parameters);
 RETURN base_row;
END $$;

CREATE FUNCTION public.configuration_candidate_proposal_receipt(p public.configuration_rule_proposals) RETURNS jsonb LANGUAGE sql
SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT jsonb_build_object('id',p.id,'revision',p.revision,'proposerId',p.proposer_id,'baseId',p.base_rule_id,
 'baseRevision',p.base_rule_revision,'supersedesId',p.supersedes_id,'changes',p.changes,
 'before',public.configuration_candidate_settings(p.base_parameters),'after',public.configuration_candidate_settings(p.proposed_parameters),
 'reason',p.reason,'createdAt',p.created_at,'executionAuthority',false)
$$;

CREATE FUNCTION public.configuration_candidate_propose(p_actor uuid,p_request uuid,p_base uuid,p_base_revision integer,p_changes jsonb,p_reason text,p_supersedes uuid DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE base_row public.financial_rule_versions%ROWTYPE; p public.configuration_rule_proposals%ROWTYPE;
 parent_row public.configuration_rule_proposals%ROWTYPE; next_params jsonb; next_revision integer:=1;
BEGIN
 PERFORM public.configuration_candidate_owner(p_actor);
 IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION 'configuration commands require read committed' USING ERRCODE='25001'; END IF;
 IF p_request IS NULL OR p_base IS NULL OR p_base_revision IS NULL OR p_base_revision<1
 OR jsonb_typeof(p_changes) IS DISTINCT FROM 'object' OR p_changes='{}'::jsonb
 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN
  RAISE EXCEPTION 'invalid proposal command' USING ERRCODE='22023';
 END IF;
 IF EXISTS(SELECT 1 FROM jsonb_object_keys(p_changes) AS k(key) WHERE k.key NOT IN ('shareholderShareBps','waiverStandInBps')) THEN
  RAISE EXCEPTION 'unsupported rule parameter' USING ERRCODE='22023';
 END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended('configuration-propose:'||p_actor::text||':'||p_request::text,0));
 SELECT * INTO p FROM public.configuration_rule_proposals q WHERE q.proposer_id=p_actor AND q.request_id=p_request;
 IF FOUND THEN
  IF p.base_rule_id IS DISTINCT FROM p_base OR p.base_rule_revision IS DISTINCT FROM p_base_revision
  OR p.changes IS DISTINCT FROM p_changes OR p.reason IS DISTINCT FROM btrim(p_reason) OR p.supersedes_id IS DISTINCT FROM p_supersedes THEN
   RAISE EXCEPTION 'proposal request conflict' USING ERRCODE='23505';
  END IF;
  RETURN public.configuration_candidate_proposal_receipt(p);
 END IF;
 LOCK TABLE public.financial_rule_versions IN SHARE MODE;
 base_row:=public.configuration_candidate_base(p_base,p_base_revision);
 next_params:=base_row.parameters||p_changes;
 PERFORM public.configuration_candidate_settings(next_params);
 IF next_params=base_row.parameters THEN RAISE EXCEPTION 'proposal has no change' USING ERRCODE='22023'; END IF;
 IF p_supersedes IS NOT NULL THEN
  SELECT * INTO parent_row FROM public.configuration_rule_proposals q WHERE q.id=p_supersedes FOR UPDATE;
  IF NOT FOUND OR parent_row.proposer_id IS DISTINCT FROM p_actor
  OR NOT EXISTS(SELECT 1 FROM public.configuration_rule_reviews d WHERE d.proposal_id=p_supersedes AND d.decision='return')
  OR EXISTS(SELECT 1 FROM public.configuration_rule_proposals q WHERE q.supersedes_id=p_supersedes) THEN
   RAISE EXCEPTION 'invalid correction predecessor' USING ERRCODE='40001';
  END IF;
  next_revision:=parent_row.revision+1;
 END IF;
 INSERT INTO public.configuration_rule_proposals(request_id,proposer_id,base_rule_id,base_rule_revision,base_calculation_version,
  base_parameters,changes,proposed_parameters,reason,supersedes_id,revision)
 VALUES(p_request,p_actor,p_base,p_base_revision,base_row.calculation_version,base_row.parameters,p_changes,next_params,btrim(p_reason),p_supersedes,next_revision)
 RETURNING * INTO p;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
 VALUES(p_actor,'user','configuration.proposal.record','configuration_rule_proposal',p.id,public.configuration_candidate_proposal_receipt(p));
 RETURN public.configuration_candidate_proposal_receipt(p);
END $$;

CREATE FUNCTION public.configuration_candidate_review(p_actor uuid,p_request uuid,p_proposal uuid,p_revision integer,p_decision text,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE p public.configuration_rule_proposals%ROWTYPE; d public.configuration_rule_reviews%ROWTYPE;
 base_row public.financial_rule_versions%ROWTYPE; receipt jsonb;
BEGIN
 PERFORM public.configuration_candidate_owner(p_actor);
 IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION 'configuration commands require read committed' USING ERRCODE='25001'; END IF;
 IF p_request IS NULL OR p_proposal IS NULL OR p_revision IS NULL OR p_revision<1 OR p_decision IS NULL
 OR p_decision NOT IN ('approve','reject','return') OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN
  RAISE EXCEPTION 'invalid review command' USING ERRCODE='22023';
 END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended('configuration-review:'||p_actor::text||':'||p_request::text,0));
 SELECT * INTO d FROM public.configuration_rule_reviews q WHERE q.reviewer_id=p_actor AND q.request_id=p_request;
 IF FOUND THEN
  IF d.proposal_id IS DISTINCT FROM p_proposal OR d.proposal_revision IS DISTINCT FROM p_revision
  OR d.decision IS DISTINCT FROM p_decision OR d.reason IS DISTINCT FROM btrim(p_reason) THEN
   RAISE EXCEPTION 'review request conflict' USING ERRCODE='23505';
  END IF;
  RETURN to_jsonb(d)||jsonb_build_object('executionAuthority',false,'published',false);
 END IF;
 LOCK TABLE public.financial_rule_versions IN SHARE MODE;
 SELECT * INTO p FROM public.configuration_rule_proposals q WHERE q.id=p_proposal FOR UPDATE;
 IF NOT FOUND OR p.revision IS DISTINCT FROM p_revision THEN RAISE EXCEPTION 'stale proposal revision' USING ERRCODE='40001'; END IF;
 IF p.proposer_id=p_actor THEN RAISE EXCEPTION 'maker cannot review own proposal' USING ERRCODE='42501'; END IF;
 IF EXISTS(SELECT 1 FROM public.configuration_rule_reviews q WHERE q.proposal_id=p.id) THEN
  RAISE EXCEPTION 'proposal already reviewed' USING ERRCODE='40001';
 END IF;
 base_row:=public.configuration_candidate_base(p.base_rule_id,p.base_rule_revision);
 IF base_row.parameters IS DISTINCT FROM p.base_parameters OR base_row.calculation_version IS DISTINCT FROM p.base_calculation_version THEN
  RAISE EXCEPTION 'stale proposal baseline' USING ERRCODE='40001';
 END IF;
 INSERT INTO public.configuration_rule_reviews(request_id,proposal_id,reviewer_id,proposal_revision,decision,reason)
 VALUES(p_request,p_proposal,p_actor,p_revision,p_decision,btrim(p_reason)) RETURNING * INTO d;
 receipt:=to_jsonb(d)||jsonb_build_object('executionAuthority',false,'published',false);
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
 VALUES(p_actor,'user','configuration.proposal.review','configuration_rule_proposal',p.id,receipt);
 RETURN receipt;
END $$;

REVOKE ALL ON FUNCTION public.configuration_evidence_immutable(),public.configuration_candidate_owner(uuid),
 public.configuration_candidate_settings(jsonb),public.configuration_candidate_base(uuid,integer),
 public.configuration_candidate_proposal_receipt(public.configuration_rule_proposals),
 public.configuration_candidate_propose(uuid,uuid,uuid,integer,jsonb,text,uuid),
 public.configuration_candidate_review(uuid,uuid,uuid,integer,text,text) FROM PUBLIC,shehnat_api_staff_review;

-- Historical read evidence only. No authority to review, publish or execute.
-- Keyset pagination uses unique UUID identity; no mutable offset.
CREATE FUNCTION public.configuration_candidate_history(p_actor uuid,p_after uuid,p_limit integer)
RETURNS jsonb LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE items jsonb;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL
 JOIN public.roles r ON r.id=ur.role_id AND r.is_active AND r.code='owner'
 JOIN public.role_permissions rp ON rp.role_id=r.id JOIN public.permissions pm ON pm.id=rp.permission_id AND pm.code='settings.manage'
 WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff') THEN
  RAISE EXCEPTION 'configuration owner required' USING ERRCODE='42501';
 END IF;
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'invalid history page size' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(q.item ORDER BY q.id),'[]'::jsonb) INTO items FROM (
  SELECT p.id,public.configuration_candidate_proposal_receipt(p)||jsonb_build_object(
    'review',CASE WHEN d.id IS NULL THEN NULL ELSE jsonb_build_object(
     'id',d.id,'reviewerId',d.reviewer_id,'proposalRevision',d.proposal_revision,'decision',d.decision,'reason',d.reason,'createdAt',d.created_at) END,
    'correctionId',c.id,'publicationAuthority',false) AS item
  FROM public.configuration_rule_proposals p
  LEFT JOIN public.configuration_rule_reviews d ON d.proposal_id=p.id
  LEFT JOIN public.configuration_rule_proposals c ON c.supersedes_id=p.id
  WHERE p_after IS NULL OR p.id>p_after ORDER BY p.id LIMIT p_limit+1
 ) q;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(items)>p_limit THEN items-p_limit ELSE items END,
  'nextCursor',CASE WHEN jsonb_array_length(items)>p_limit THEN items->(p_limit-1)->>'id' ELSE NULL END);
END $$;
REVOKE ALL ON FUNCTION public.configuration_candidate_history(uuid,uuid,integer) FROM PUBLIC,shehnat_api_staff_review;

-- Discover only the unique current approved baseline; never expose arbitrary parameters.
CREATE FUNCTION public.configuration_candidate_current(p_actor uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE r public.financial_rule_versions%ROWTYPE; n bigint; settings jsonb; v_as_of timestamptz;
BEGIN
 PERFORM public.configuration_candidate_owner(p_actor);
 LOCK TABLE public.financial_rule_versions IN SHARE MODE;
 v_as_of:=clock_timestamp();
 SELECT count(*) INTO n FROM public.financial_rule_versions f WHERE f.code='listing_settlement'
 AND f.status='approved' AND f.effective_from<=v_as_of AND (f.effective_to IS NULL OR f.effective_to>v_as_of);
 IF n<>1 THEN RETURN jsonb_build_object('baseline',NULL,'reason',CASE WHEN n=0 THEN 'no_approved_rule' ELSE 'ambiguous_approved_rule' END,'publicationAuthority',false); END IF;
 SELECT * INTO r FROM public.financial_rule_versions f WHERE f.code='listing_settlement'
 AND f.status='approved' AND f.effective_from<=v_as_of AND (f.effective_to IS NULL OR f.effective_to>v_as_of);
 BEGIN settings:=public.configuration_candidate_settings(r.parameters);
 EXCEPTION WHEN invalid_parameter_value THEN RETURN jsonb_build_object('baseline',NULL,'reason','unsupported_rule_parameters','publicationAuthority',false);
 END;
 RETURN jsonb_build_object('baseline',jsonb_build_object('id',r.id,'revision',r.revision,'settings',settings),'reason',NULL,'publicationAuthority',false);
END $$;
REVOKE ALL ON FUNCTION public.configuration_candidate_current(uuid) FROM PUBLIC,shehnat_api_staff_review;
-- Restricted actor-bound proposal/history capabilities only. Independent review
-- remains ungranted until reviewer policy is reconciled. No publication.
ALTER FUNCTION public.configuration_candidate_propose(uuid,uuid,uuid,integer,jsonb,text,uuid) SECURITY DEFINER;
ALTER FUNCTION public.configuration_candidate_history(uuid,uuid,integer) SECURITY DEFINER;
GRANT EXECUTE ON FUNCTION public.configuration_candidate_current(uuid),public.configuration_candidate_propose(uuid,uuid,uuid,integer,jsonb,text,uuid),public.configuration_candidate_history(uuid,uuid,integer) TO shehnat_api_staff_review;
-- No review authority, publication command or update of any existing rule.

-- Read-only exact-command reconciliation. No row is not evidence of failure.
CREATE FUNCTION public.configuration_candidate_proposal_outcome(p_actor uuid,p_request uuid,p_base uuid,p_base_revision integer,p_changes jsonb,p_reason text,p_supersedes uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE p public.configuration_rule_proposals%ROWTYPE;
BEGIN
 PERFORM public.configuration_candidate_owner(p_actor);
 IF p_request IS NULL OR p_base IS NULL OR p_base_revision IS NULL OR p_base_revision<1
 OR jsonb_typeof(p_changes) IS DISTINCT FROM 'object' OR p_changes='{}'::jsonb
 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid proposal outcome query' USING ERRCODE='22023'; END IF;
 IF EXISTS(SELECT 1 FROM jsonb_object_keys(p_changes) k(key) WHERE k.key NOT IN ('shareholderShareBps','waiverStandInBps')) THEN
  RAISE EXCEPTION 'invalid proposal outcome parameters' USING ERRCODE='22023';
 END IF;
 SELECT * INTO p FROM public.configuration_rule_proposals q WHERE q.proposer_id=p_actor AND q.request_id=p_request;
 IF NOT FOUND THEN RETURN jsonb_build_object('state','not_observed','receipt',NULL,'publicationAuthority',false); END IF;
 IF p.base_rule_id IS DISTINCT FROM p_base OR p.base_rule_revision IS DISTINCT FROM p_base_revision
 OR p.changes IS DISTINCT FROM p_changes OR p.reason IS DISTINCT FROM btrim(p_reason) OR p.supersedes_id IS DISTINCT FROM p_supersedes THEN
  RAISE EXCEPTION 'proposal request conflict' USING ERRCODE='23505';
 END IF;
 RETURN jsonb_build_object('state','recorded','receipt',public.configuration_candidate_proposal_receipt(p),'publicationAuthority',false);
END $$;
REVOKE ALL ON FUNCTION public.configuration_candidate_proposal_outcome(uuid,uuid,uuid,integer,jsonb,text,uuid) FROM PUBLIC,shehnat_api_staff_review;
GRANT EXECUTE ON FUNCTION public.configuration_candidate_proposal_outcome(uuid,uuid,uuid,integer,jsonb,text,uuid) TO shehnat_api_staff_review;
COMMIT;
