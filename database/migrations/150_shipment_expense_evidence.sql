BEGIN;
-- Group 08 provisional reservation 150. Staff proof is distinct from the
-- legacy manager-level expense_evidence type, and never posts money.
CREATE TABLE public.shipment_expense_evidence_uploads(
 document_version_id uuid PRIMARY KEY REFERENCES public.document_versions(id),
 shipment_id uuid NOT NULL REFERENCES public.shipments(id),
 uploaded_by uuid NOT NULL REFERENCES public.users(id),
 request_key uuid NOT NULL,
 created_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(uploaded_by,request_key)
);
CREATE INDEX ix_expense_evidence_uploads_scope ON public.shipment_expense_evidence_uploads(shipment_id,document_version_id);
ALTER TABLE public.shipment_expense_evidence_uploads ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.shipment_expense_evidence_uploads FROM PUBLIC,shehnat_api_trade;
CREATE TRIGGER immutable_expense_evidence_upload BEFORE UPDATE OR DELETE ON public.shipment_expense_evidence_uploads
 FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();

CREATE FUNCTION public.ops_expense_evidence_scope(p_actor uuid,p_shipment uuid) RETURNS uuid
LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp AS $scope$
DECLARE l public.listings%ROWTYPE;
BEGIN
 IF public.shipment_actor(p_actor,NULL::uuid) IS DISTINCT FROM 'operations' THEN RAISE EXCEPTION 'operations required' USING ERRCODE='42501'; END IF;
 SELECT ls.* INTO l FROM public.listings ls JOIN public.shipments sh ON sh.listing_version_id=ls.approved_version_id WHERE sh.id=p_shipment;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF l.status<>'live' OR public.shipment_written_off(p_shipment)
  OR NOT EXISTS(SELECT 1 FROM public.shipment_execution_runs WHERE shipment_id=p_shipment)
  OR EXISTS(SELECT 1 FROM public.listing_cancellations WHERE listing_id=l.id AND status IN ('proposed','approved','executed'))
  OR EXISTS(SELECT 1 FROM public.settlements WHERE listing_id=l.id)
 THEN RAISE EXCEPTION 'shipment unavailable' USING ERRCODE='40001'; END IF;
 RETURN l.manager_party_id;
END $scope$;

CREATE FUNCTION public.ops_expense_evidence(p_actor uuid,p_shipment uuid,p_after uuid,p_limit integer)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $read$
DECLARE manager uuid; items jsonb;
BEGIN
 manager:=public.ops_expense_evidence_scope(p_actor,p_shipment);
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'invalid page size' USING ERRCODE='22023'; END IF;
 -- Only explicitly scoped uploads or evidence already linked to an expense
 -- on this shipment. Never enumerate the manager's unrelated documents.
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q."documentVersionId"),'[]'::jsonb) INTO items FROM (
  SELECT v.id AS "documentVersionId",v.original_filename AS filename,v.mime_type AS "mimeType",v.size_bytes::text AS "sizeBytes",v.created_at AS "uploadedAt"
  FROM public.document_versions v JOIN public.documents d ON d.id=v.document_id
  WHERE (p_after IS NULL OR v.id>p_after) AND d.owner_party_id=manager AND d.status='active' AND v.scan_status='clean'
   AND ((d.document_type='shipment_expense_evidence' AND EXISTS(SELECT 1 FROM public.shipment_expense_evidence_uploads u WHERE u.document_version_id=v.id AND u.shipment_id=p_shipment))
     OR (d.document_type='expense_evidence' AND EXISTS(SELECT 1 FROM public.shipment_expenses e WHERE e.shipment_id=p_shipment AND e.evidence_version_id=v.id)))
  ORDER BY v.id LIMIT p_limit+1) q;
 RETURN jsonb_build_object('shipmentId',p_shipment,'items',CASE WHEN jsonb_array_length(items)>p_limit THEN items-p_limit ELSE items END,'hasMore',jsonb_array_length(items)>p_limit);
END $read$;

CREATE FUNCTION public.ops_expense_evidence_upload(p_actor uuid,p_shipment uuid,p_request uuid,p_filename text,p_mime text,p_size bigint,p_hash text,p_storage text,p_key text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $upload$
DECLARE manager uuid; prior record; did uuid; vid uuid;
BEGIN
 PERFORM public.ops_expense_evidence_scope(p_actor,p_shipment);
 PERFORM public.expense_context(p_shipment);
 manager:=public.ops_expense_evidence_scope(p_actor,p_shipment);
 IF p_request IS NULL OR p_filename IS NULL OR length(btrim(p_filename)) NOT BETWEEN 1 AND 200 OR length(p_filename)>200
  OR strpos(p_filename,'/')>0 OR strpos(p_filename,chr(92))>0 OR p_filename ~ '[[:cntrl:]]'
  OR p_mime IS NULL OR p_mime NOT IN ('application/pdf','image/jpeg','image/png')
  OR p_size IS NULL OR p_size NOT BETWEEN 1 AND 5242880 OR p_hash IS NULL OR p_hash !~ '^[0-9a-f]{64}$'
  OR p_storage IS NULL OR p_storage !~ '^[0-9a-f]{64}$' OR p_key IS NULL OR length(btrim(p_key)) NOT BETWEEN 1 AND 200
 THEN RAISE EXCEPTION 'invalid evidence metadata' USING ERRCODE='22023'; END IF;
 SELECT e.*,v.original_filename,v.mime_type,v.size_bytes,v.sha256,v.scan_status,d.status AS document_status,d.owner_party_id,d.document_type INTO prior
 FROM public.shipment_expense_evidence_uploads e JOIN public.document_versions v ON v.id=e.document_version_id JOIN public.documents d ON d.id=v.document_id
 WHERE e.uploaded_by=p_actor AND e.request_key=p_request;
 IF FOUND THEN
  IF prior.shipment_id<>p_shipment OR prior.original_filename<>p_filename OR prior.mime_type<>p_mime OR prior.size_bytes<>p_size OR prior.sha256::text<>p_hash
  THEN RAISE EXCEPTION 'expense evidence idempotency conflict' USING ERRCODE='40001'; END IF;
  IF prior.scan_status<>'clean' OR prior.document_status<>'active' OR prior.owner_party_id<>manager OR prior.document_type<>'shipment_expense_evidence'
  THEN RAISE EXCEPTION 'clean expense evidence unavailable' USING ERRCODE='23514'; END IF;
  RETURN jsonb_build_object('shipmentId',p_shipment,'documentVersionId',prior.document_version_id,'scanStatus','clean','replayed',true);
 END IF;
 INSERT INTO public.documents(owner_party_id,document_type,created_by) VALUES(manager,'shipment_expense_evidence',p_actor) RETURNING id INTO did;
 INSERT INTO public.document_versions(document_id,revision,original_filename,mime_type,size_bytes,sha256,storage_key,encryption_key_id,scan_status,uploaded_by)
 VALUES(did,1,p_filename,p_mime,p_size,p_hash,p_storage,p_key,'clean',p_actor) RETURNING id INTO vid;
 INSERT INTO public.shipment_expense_evidence_uploads(document_version_id,shipment_id,uploaded_by,request_key) VALUES(vid,p_shipment,p_actor,p_request);
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
 VALUES(p_actor,'user','shipment.expense_evidence_upload','document_version',vid,jsonb_build_object('shipmentId',p_shipment));
 RETURN jsonb_build_object('shipmentId',p_shipment,'documentVersionId',vid,'scanStatus','clean','replayed',false);
END $upload$;

-- Preserve legacy manager evidence and all existing approval/payment callers.
-- Newly uploaded staff documents require a matching immutable shipment link.
CREATE OR REPLACE FUNCTION public.expense_evidence_valid(p_document uuid,p_manager uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $valid$
 SELECT EXISTS(SELECT 1 FROM public.document_versions dv JOIN public.documents d ON d.id=dv.document_id
 WHERE dv.id=p_document AND d.owner_party_id=p_manager AND d.status='active' AND dv.scan_status='clean'
 AND (d.document_type='expense_evidence' OR (d.document_type='shipment_expense_evidence' AND EXISTS(
  SELECT 1 FROM public.shipment_expense_evidence_uploads e JOIN public.shipments s ON s.id=e.shipment_id
  JOIN public.listing_versions v ON v.id=s.listing_version_id JOIN public.listings l ON l.id=v.listing_id
  WHERE e.document_version_id=dv.id AND l.manager_party_id=p_manager))))
$valid$;

CREATE FUNCTION public.guard_scoped_expense_evidence() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $guard$
BEGIN
 IF EXISTS(SELECT 1 FROM public.document_versions v JOIN public.documents d ON d.id=v.document_id WHERE v.id=NEW.evidence_version_id AND d.document_type='shipment_expense_evidence')
 AND NOT EXISTS(SELECT 1 FROM public.shipment_expense_evidence_uploads e WHERE e.document_version_id=NEW.evidence_version_id AND e.shipment_id=NEW.shipment_id)
 THEN RAISE EXCEPTION 'expense evidence belongs to another shipment' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $guard$;
CREATE TRIGGER guard_scoped_expense_evidence BEFORE INSERT OR UPDATE ON public.shipment_expenses
 FOR EACH ROW EXECUTE FUNCTION public.guard_scoped_expense_evidence();

-- The generic legacy Step evidence matcher must not accept the new internal
-- expense purpose even if a Step requirement happens to have that name.
CREATE FUNCTION public.guard_expense_evidence_step_use() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $guard$
BEGIN
 IF EXISTS(SELECT 1 FROM public.document_versions v JOIN public.documents d ON d.id=v.document_id WHERE v.id=NEW.document_version_id AND d.document_type='shipment_expense_evidence')
 THEN RAISE EXCEPTION 'expense evidence is not Step evidence' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $guard$;
CREATE TRIGGER guard_expense_evidence_step_use BEFORE INSERT OR UPDATE ON public.shipment_execution_evidence
 FOR EACH ROW EXECUTE FUNCTION public.guard_expense_evidence_step_use();

REVOKE ALL ON FUNCTION public.ops_expense_evidence_scope(uuid,uuid),
 public.ops_expense_evidence(uuid,uuid,uuid,integer),
 public.ops_expense_evidence_upload(uuid,uuid,uuid,text,text,bigint,text,text,text),
 public.guard_scoped_expense_evidence(),public.guard_expense_evidence_step_use() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.ops_expense_evidence(uuid,uuid,uuid,integer),
 public.ops_expense_evidence_upload(uuid,uuid,uuid,text,text,bigint,text,text,text) TO shehnat_api_trade;
COMMIT;
