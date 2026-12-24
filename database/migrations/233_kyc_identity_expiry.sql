BEGIN;
SET LOCAL search_path=public,pg_catalog;

-- POL-02: record the ID expiry date and refuse expired IDs. One row per
-- submitted revision. Revisions submitted before this migration have no row and
-- are not backfilled; they stay reviewable.
CREATE TABLE identity_document_expiries (
 application_version_id uuid PRIMARY KEY REFERENCES application_versions(id),
 expiry_date date NOT NULL,
 created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TRIGGER immutable_identity_document_expiries BEFORE UPDATE OR DELETE ON identity_document_expiries FOR EACH ROW EXECUTE FUNCTION reject_application_snapshot_change();
REVOKE ALL ON identity_document_expiries FROM PUBLIC;

-- Delegates to the existing command for every other rule, then records the date.
-- An ID is valid through its expiry date. Any failure rolls back the submission.
CREATE FUNCTION public.kyc_submit_complete(p_actor uuid,p_application uuid,p_version integer,p_dob date,p_nationality uuid,p_residence uuid,p_occupation text,p_source text,p_docs uuid[],p_ack boolean,p_snapshot bytea,p_key text,p_hash text,p_first text,p_last text,p_mobile text,p_address jsonb,p_legal uuid[],p_request text,p_id_expiry date)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb;
BEGIN
 IF p_id_expiry IS NULL THEN RAISE EXCEPTION 'invalid_submission' USING ERRCODE='22023'; END IF;
 result:=public.kyc_submit_complete(p_actor,p_application,p_version,p_dob,p_nationality,p_residence,p_occupation,p_source,p_docs,p_ack,p_snapshot,p_key,p_hash,p_first,p_last,p_mobile,p_address,p_legal,p_request);
 IF p_id_expiry<current_date THEN RAISE EXCEPTION 'id_expired' USING ERRCODE='23514'; END IF;
 INSERT INTO public.identity_document_expiries(application_version_id,expiry_date)
 SELECT v.id,p_id_expiry FROM public.application_versions v WHERE v.application_id=p_application AND v.revision=(result->>'revision')::integer;
 RETURN result;
END $$;
REVOKE ALL ON FUNCTION public.kyc_submit_complete(uuid,uuid,integer,date,uuid,uuid,text,text,uuid[],boolean,bytea,text,text,text,text,text,jsonb,uuid[],text,date) FROM PUBLIC;
-- The service login must not be able to submit without a date.
REVOKE EXECUTE ON FUNCTION public.kyc_submit_complete(uuid,uuid,integer,date,uuid,uuid,text,text,uuid[],boolean,bytea,text,text,text,text,text,jsonb,uuid[],text) FROM shehnat_api_onboarding;
GRANT EXECUTE ON FUNCTION public.kyc_submit_complete(uuid,uuid,integer,date,uuid,uuid,text,text,uuid[],boolean,bytea,text,text,text,text,text,jsonb,uuid[],text,date) TO shehnat_api_onboarding;

-- An ID can expire while its review waits. Guard the approval action itself so
-- every approval path is covered. Return and reject remain available.
CREATE FUNCTION public.kyc_refuse_expired_id_approval() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF EXISTS(SELECT 1 FROM public.approval_requests r JOIN public.approval_subjects s ON s.id=r.subject_id JOIN public.identity_document_expiries e ON e.application_version_id=s.application_version_id WHERE r.id=NEW.request_id AND r.subject_type='identity_kyc' AND e.expiry_date<current_date) THEN
  RAISE EXCEPTION 'id_expired' USING ERRCODE='23514';
 END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.kyc_refuse_expired_id_approval() FROM PUBLIC;
CREATE TRIGGER kyc_refuse_expired_id_approval BEFORE INSERT ON approval_actions FOR EACH ROW WHEN (NEW.action='approve') EXECUTE FUNCTION public.kyc_refuse_expired_id_approval();
COMMIT;
