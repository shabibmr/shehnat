BEGIN;
SET LOCAL search_path=public,pg_catalog;

-- ADR 0027: Single-container, single-product Listings (13-field Product & Container spec)
--           and two-tier route-history / Usual Export Steps auto-fill.
-- Broker M3 + Issue #237 write side:
--   * Soft-delete unsubmitted drafts (deleted_at)
--   * Optional broker-entered estimated_stage_dates (stages 0-6)
--   * Investor-visible flag on document_links (ADR 0004: staff-only trade_po/trade_so forced false)

ALTER TABLE public.listings
  ADD COLUMN IF NOT EXISTS deleted_at timestamptz;

ALTER TABLE public.listing_versions
  ADD COLUMN IF NOT EXISTS estimated_stage_dates jsonb
  CHECK (estimated_stage_dates IS NULL OR jsonb_typeof(estimated_stage_dates) = 'object');

ALTER TABLE public.shipments
  ADD COLUMN IF NOT EXISTS product_name text,
  ADD COLUMN IF NOT EXISTS hs_code text,
  ADD COLUMN IF NOT EXISTS grade_spec text,
  ADD COLUMN IF NOT EXISTS container_type text CHECK (container_type IS NULL OR container_type IN ('20ft Dry','40ft Dry','40ft High Cube','20ft Reefer','40ft Reefer')),
  ADD COLUMN IF NOT EXISTS temperature_handling text,
  ADD COLUMN IF NOT EXISTS incoterm text CHECK (incoterm IS NULL OR incoterm IN ('FOB','CIF','CFR','EXW','DAP','DDP')),
  ADD COLUMN IF NOT EXISTS port_of_loading text,
  ADD COLUMN IF NOT EXISTS port_of_discharge text,
  ADD COLUMN IF NOT EXISTS packaging text,
  ADD COLUMN IF NOT EXISTS required_certificates text;

ALTER TABLE public.document_links
  ADD COLUMN IF NOT EXISTS investor_visible boolean NOT NULL DEFAULT false;

-- ADR 0027: Two-tier Step plan suggestion for a (Category, Origin, Destination) route.
-- Tier 1: Latest platform-wide approved, live, or completed listing matching route (no counterparty identities leaked).
-- Tier 2: Fallback "Usual Steps for Export of Products" (6 steps across Stages 1-5).
CREATE OR REPLACE FUNCTION public.listing_route_step_suggestion(
  p_actor uuid,
  p_category uuid,
  p_origin uuid,
  p_destination uuid
) RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE
  v_id uuid;
  s_id uuid;
  steps_json jsonb;
BEGIN
  IF NOT EXISTS(
    SELECT 1 FROM public.parties p
    JOIN public.users u ON u.id = p.user_id
    JOIN public.manager_profiles m ON m.party_id = p.id
    JOIN public.party_roles pr ON pr.party_id = p.id AND pr.role_code = 'manager' AND pr.status = 'active'
    WHERE u.id = p_actor AND u.account_type = 'customer' AND u.status = 'active'
      AND p.status = 'active' AND p.kyc_status = 'approved'
  ) THEN
    RAISE EXCEPTION 'manager_required' USING ERRCODE='42501';
  END IF;

  IF p_origin = p_destination THEN
    RAISE EXCEPTION 'same_country' USING ERRCODE='23514';
  END IF;

  SELECT lv.id, sh.id INTO v_id, s_id
  FROM public.listings l
  JOIN public.listing_versions lv ON lv.id = coalesce(l.approved_version_id, (
    SELECT x.id FROM public.listing_versions x WHERE x.listing_id = l.id AND x.revision = l.current_revision LIMIT 1
  ))
  JOIN public.shipments sh ON sh.listing_version_id = lv.id AND sh.shipment_number = 1
  WHERE l.status IN ('approved','live','completed')
    AND l.deleted_at IS NULL
    AND lv.category_id = p_category
    AND lv.origin_country_id = p_origin
    AND lv.destination_country_id = p_destination
  ORDER BY coalesce(l.completed_at, l.live_at, lv.created_at) DESC, lv.id DESC
  LIMIT 1;

  IF s_id IS NOT NULL THEN
    SELECT coalesce(jsonb_agg(
      jsonb_build_object(
        'name', st.name,
        'ownerKind', st.owner_kind,
        'durationDays', st.planned_duration_days,
        'costCents', st.planned_cost_cents::text,
        'stageNo', sg.stage_no,
        'verificationRequired', st.verification_required,
        'requiredDocuments', coalesce((
          SELECT jsonb_agg(r.document_type ORDER BY r.document_type)
          FROM public.shipment_step_requirements r
          WHERE r.step_id = st.id
        ), '[]'::jsonb)
      ) ORDER BY st.sequence_no
    ), '[]'::jsonb) INTO steps_json
    FROM public.shipment_steps st
    LEFT JOIN public.shipment_stages sg ON sg.id = st.stage_id
    WHERE st.shipment_id = s_id;

    IF jsonb_array_length(steps_json) >= 5 THEN
      RETURN jsonb_build_object(
        'source', 'route_history',
        'templateName', 'Latest matched route plan',
        'steps', steps_json
      );
    END IF;
  END IF;

  RETURN jsonb_build_object(
    'source', 'default_export_template',
    'templateName', 'Usual Steps for Export of Products',
    'steps', jsonb_build_array(
      jsonb_build_object('name','Supplier Sourcing & Purchase Confirmation','ownerKind','manager','durationDays',4,'costCents','0','stageNo',1,'verificationRequired',true,'requiredDocuments',jsonb_build_array('supplier_invoice','packing_list')),
      jsonb_build_object('name','Quality Inspection, Grading & Packing','ownerKind','manager','durationDays',3,'costCents','0','stageNo',1,'verificationRequired',true,'requiredDocuments',jsonb_build_array('inspection_report','phytosanitary_or_quality_cert')),
      jsonb_build_object('name','Export Customs Clearance & Origin Certificates','ownerKind','operations','durationDays',3,'costCents','0','stageNo',2,'verificationRequired',true,'requiredDocuments',jsonb_build_array('export_declaration','certificate_of_origin')),
      jsonb_build_object('name','Port Loading, Container Seal & Ocean Freight','ownerKind','operations','durationDays',14,'costCents','0','stageNo',3,'verificationRequired',true,'requiredDocuments',jsonb_build_array('bill_of_lading','marine_insurance')),
      jsonb_build_object('name','Destination Customs Clearance & Discharge','ownerKind','operations','durationDays',4,'costCents','0','stageNo',4,'verificationRequired',true,'requiredDocuments',jsonb_build_array('import_clearance','delivery_order')),
      jsonb_build_object('name','Buyer Delivery, Acceptance & Sale Proceeds','ownerKind','operations','durationDays',5,'costCents','0','stageNo',5,'verificationRequired',true,'requiredDocuments',jsonb_build_array('buyer_delivery_note','payment_receipt'))
    )
  );
END $$;
REVOKE ALL ON FUNCTION public.listing_route_step_suggestion(uuid,uuid,uuid,uuid) FROM PUBLIC;

-- Broker M3: Delete an unsubmitted draft (soft delete preserves audit trail).
CREATE OR REPLACE FUNCTION public.trade_delete_listing_draft(
  p_actor uuid,
  p_listing uuid,
  p_version integer
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE
  pid uuid;
  l public.listings%ROWTYPE;
BEGIN
  SELECT p.id INTO pid
  FROM public.parties p
  JOIN public.users u ON u.id = p.user_id
  JOIN public.manager_profiles m ON m.party_id = p.id
  JOIN public.party_roles pr ON pr.party_id = p.id AND pr.role_code = 'manager' AND pr.status = 'active'
  WHERE u.id = p_actor AND u.account_type = 'customer' AND u.status = 'active'
    AND p.status = 'active' AND p.kyc_status = 'approved'
    AND EXISTS(
      SELECT 1 FROM public.user_roles ur
      JOIN public.roles ro ON ro.id = ur.role_id AND ro.is_active
      JOIN public.role_permissions rp ON rp.role_id = ro.id
      JOIN public.permissions pm ON pm.id = rp.permission_id
      WHERE ur.user_id = u.id AND ur.revoked_at IS NULL AND pm.code = 'listing.create'
    )
  FOR UPDATE OF p;
  IF NOT FOUND THEN RAISE EXCEPTION 'manager_required' USING ERRCODE='42501'; END IF;

  SELECT * INTO l FROM public.listings WHERE id = p_listing AND manager_party_id = pid AND deleted_at IS NULL FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
  IF p_version IS NULL OR p_version < 1 THEN RAISE EXCEPTION 'invalid_version' USING ERRCODE='22023'; END IF;
  IF l.status <> 'draft' OR l.version <> p_version THEN RAISE EXCEPTION 'stale_draft' USING ERRCODE='40001'; END IF;
  IF EXISTS(
    SELECT 1 FROM public.listing_versions lv
    JOIN public.approval_subjects sub ON sub.listing_version_id = lv.id
    WHERE lv.listing_id = l.id
  ) THEN
    RAISE EXCEPTION 'already_submitted' USING ERRCODE='40001';
  END IF;

  UPDATE public.listings SET status='withdrawn', deleted_at=now(), version=version+1 WHERE id=l.id;
  INSERT INTO public.listing_status_history(listing_id,previous_status,new_status,actor_id,reason)
  VALUES(l.id,l.status,'withdrawn',p_actor,'draft_deleted_by_broker');
  INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
  VALUES(p_actor,'user','listing.draft_deleted','listing',l.id,jsonb_build_object('previousVersion',p_version));

  RETURN jsonb_build_object('id',l.id,'deleted',true,'version',l.version+1);
END $$;
REVOKE ALL ON FUNCTION public.trade_delete_listing_draft(uuid,uuid,integer) FROM PUBLIC;

-- Issue #237 write side: Store optional broker-entered estimated dates for stages 0-6.
-- Never invents dates; keys must be in {'0','1','2','3','4','5','6'} and values valid YYYY-MM-DD strings or null.
CREATE OR REPLACE FUNCTION public.trade_save_listing_stage_dates(
  p_actor uuid,
  p_listing uuid,
  p_version integer,
  p_dates jsonb
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE
  pid uuid;
  l public.listings%ROWTYPE;
  lv public.listing_versions%ROWTYPE;
  k text;
  val jsonb;
  cleaned jsonb := '{}'::jsonb;
BEGIN
  SELECT p.id INTO pid
  FROM public.parties p
  JOIN public.users u ON u.id = p.user_id
  JOIN public.party_roles pr ON pr.party_id = p.id AND pr.role_code = 'manager' AND pr.status = 'active'
  WHERE u.id = p_actor AND u.account_type = 'customer' AND u.status = 'active'
    AND p.status = 'active' AND p.kyc_status = 'approved'
  FOR UPDATE OF p;
  IF NOT FOUND THEN RAISE EXCEPTION 'manager_required' USING ERRCODE='42501'; END IF;

  SELECT * INTO l FROM public.listings WHERE id = p_listing AND manager_party_id = pid AND deleted_at IS NULL FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
  IF p_version IS NULL OR p_version < 1 THEN RAISE EXCEPTION 'invalid_version' USING ERRCODE='22023'; END IF;
  IF l.version <> p_version THEN RAISE EXCEPTION 'stale_listing' USING ERRCODE='40001'; END IF;
  IF l.status NOT IN ('draft','returned','approved','live') THEN RAISE EXCEPTION 'stage_dates_not_editable' USING ERRCODE='40001'; END IF;
  IF jsonb_typeof(p_dates) IS DISTINCT FROM 'object' THEN RAISE EXCEPTION 'invalid_stage_dates' USING ERRCODE='22023'; END IF;

  FOR k, val IN SELECT key, value FROM jsonb_each(p_dates) LOOP
    IF k !~ '^[0-6]$' THEN RAISE EXCEPTION 'invalid_stage_dates' USING ERRCODE='22023'; END IF;
    IF jsonb_typeof(val) = 'null' THEN
      CONTINUE;
    END IF;
    IF jsonb_typeof(val) IS DISTINCT FROM 'string' OR (val#>>'{}') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN
      RAISE EXCEPTION 'invalid_stage_dates' USING ERRCODE='22023';
    END IF;
    -- Validate real calendar date (reject e.g. 2026-02-30).
    PERFORM (val#>>'{}')::date;
    cleaned := cleaned || jsonb_build_object(k, val#>>'{}');
  END LOOP;

  SELECT * INTO lv FROM public.listing_versions WHERE listing_id = l.id AND revision = l.current_revision FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'missing_listing_version' USING ERRCODE='40001'; END IF;

  UPDATE public.listing_versions SET estimated_stage_dates = cleaned WHERE id = lv.id;
  UPDATE public.listings SET version = version + 1 WHERE id = l.id;
  INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
  VALUES(p_actor,'user','listing.stage_dates_saved','listing',l.id,jsonb_build_object('revision',lv.revision,'stageKeys',(SELECT coalesce(jsonb_agg(key ORDER BY key),'[]'::jsonb) FROM jsonb_object_keys(cleaned) key)));

  RETURN jsonb_build_object('id',l.id,'revision',lv.revision,'version',l.version+1,'estimatedStageDates',cleaned);
END $$;
REVOKE ALL ON FUNCTION public.trade_save_listing_stage_dates(uuid,uuid,integer,jsonb) FROM PUBLIC;

-- Issue #237 write side: Link a typed listing document with investor visibility flag.
-- ADR 0004: trade_po and trade_so are ALWAYS staff-only (investor_visible forced false).
CREATE OR REPLACE FUNCTION public.trade_link_listing_document(
  p_actor uuid,
  p_listing uuid,
  p_version integer,
  p_document_version uuid,
  p_purpose text,
  p_investor_visible boolean
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE
  pid uuid;
  l public.listings%ROWTYPE;
  lv public.listing_versions%ROWTYPE;
  vis boolean;
BEGIN
  SELECT p.id INTO pid
  FROM public.parties p
  JOIN public.users u ON u.id = p.user_id
  JOIN public.party_roles pr ON pr.party_id = p.id AND pr.role_code = 'manager' AND pr.status = 'active'
  WHERE u.id = p_actor AND u.account_type = 'customer' AND u.status = 'active'
    AND p.status = 'active' AND p.kyc_status = 'approved'
  FOR UPDATE OF p;
  IF NOT FOUND THEN RAISE EXCEPTION 'manager_required' USING ERRCODE='42501'; END IF;

  IF p_purpose NOT IN ('listing_evidence','trade_po','trade_so','certificate','inspection_report','bill_of_lading','packing_list','invoice') THEN
    RAISE EXCEPTION 'invalid_document_purpose' USING ERRCODE='22023';
  END IF;

  SELECT * INTO l FROM public.listings WHERE id = p_listing AND manager_party_id = pid AND deleted_at IS NULL FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
  IF l.version <> p_version THEN RAISE EXCEPTION 'stale_listing' USING ERRCODE='40001'; END IF;

  SELECT * INTO lv FROM public.listing_versions WHERE listing_id = l.id AND revision = l.current_revision;
  IF NOT FOUND THEN RAISE EXCEPTION 'missing_listing_version' USING ERRCODE='40001'; END IF;

  IF NOT EXISTS(
    SELECT 1 FROM public.document_versions dv
    JOIN public.documents d ON d.id = dv.document_id
    WHERE dv.id = p_document_version AND d.owner_party_id = pid AND d.status = 'active' AND dv.scan_status = 'clean'
  ) THEN
    RAISE EXCEPTION 'invalid_evidence' USING ERRCODE='23514';
  END IF;

  -- ADR 0004 hard invariant: trade PO/SO files are staff-only and never investor-visible.
  vis := CASE WHEN p_purpose IN ('trade_po','trade_so') THEN false ELSE coalesce(p_investor_visible, false) END;

  INSERT INTO public.document_links(document_version_id, listing_version_id, purpose, linked_by, investor_visible)
  VALUES(p_document_version, lv.id, p_purpose, p_actor, vis)
  ON CONFLICT (listing_version_id, purpose, document_version_id) WHERE listing_version_id IS NOT NULL DO NOTHING;

  INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
  VALUES(p_actor,'user','listing.document_linked','listing',l.id,
    jsonb_build_object('documentVersionId',p_document_version,'purpose',p_purpose,'investorVisible',vis));

  RETURN jsonb_build_object(
    'listingId', l.id,
    'listingVersionId', lv.id,
    'documentVersionId', p_document_version,
    'purpose', p_purpose,
    'investorVisible', vis
  );
END $$;
REVOKE ALL ON FUNCTION public.trade_link_listing_document(uuid,uuid,integer,uuid,text,boolean) FROM PUBLIC;

-- Issue #237 read side: Investor-visible listing documents for entitled investors only.
-- Never returns trade_po / trade_so or documents where investor_visible = false.
CREATE OR REPLACE FUNCTION public.investor_listing_documents(p_actor uuid, p_listing uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE
  v_id uuid;
  docs jsonb;
BEGIN
  -- Reuse 065 investor access gate (raises 42501/P0002 when unauthorized or not found).
  PERFORM public.investor_listing_progress(p_actor, p_listing);

  SELECT l.approved_version_id INTO v_id FROM public.listings l WHERE l.id = p_listing AND l.deleted_at IS NULL;
  IF v_id IS NULL THEN
    RETURN jsonb_build_object('items', '[]'::jsonb);
  END IF;

  SELECT coalesce(jsonb_agg(
    jsonb_build_object(
      'documentVersionId', dv.id,
      'purpose', dl.purpose,
      'mimeType', dv.mime_type,
      'sizeBytes', dv.size_bytes::text,
      'createdAt', dv.created_at
    ) ORDER BY dv.created_at DESC, dv.id DESC
  ), '[]'::jsonb) INTO docs
  FROM public.document_links dl
  JOIN public.document_versions dv ON dv.id = dl.document_version_id
  JOIN public.documents d ON d.id = dv.document_id
  WHERE dl.listing_version_id = v_id
    AND dl.investor_visible = true
    AND dl.purpose NOT IN ('trade_po','trade_so')
    AND d.status = 'active'
    AND dv.scan_status = 'clean';

  RETURN jsonb_build_object('items', docs);
END $$;
REVOKE ALL ON FUNCTION public.investor_listing_documents(uuid,uuid) FROM PUBLIC;

-- Update trade_save_listing_plan to accept optional ADR 0027 fields (supplier, 13-field product/container spec,
-- singleContainer=true enforcement, and unpinned=true draft editability).
CREATE OR REPLACE FUNCTION public.trade_save_listing_plan(p_actor uuid,p_listing uuid,p_plan jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE
  pid uuid; l public.listings%ROWTYPE; v uuid; sid uuid; stid uuid; stageid uuid; rev integer;
  sh jsonb; st jsonb; item jsonb; doc jsonb; req jsonb;
  i integer:=0; j integer; duration integer; cycle integer:=0; target bigint:=0; sale bigint:=0;
  minval bigint; tags integer[]; origin uuid; dest uuid; buyer uuid; supplier_country uuid; cat uuid; ruleid uuid;
  totals record; pin_id uuid; pin record; previous_pin public.shipment_steps%ROWTYPE;
  is_unpinned boolean := coalesce((p_plan->>'unpinned')::boolean, false);
  is_single boolean := coalesce((p_plan->>'singleContainer')::boolean, false);
BEGIN
  SELECT p.id INTO pid FROM public.parties p JOIN public.users u ON u.id=p.user_id JOIN public.manager_profiles m ON m.party_id=p.id JOIN public.party_roles pr ON pr.party_id=p.id AND pr.role_code='manager' AND pr.status='active'
  WHERE u.id=p_actor AND u.account_type='customer' AND u.status='active' AND p.status='active' AND p.kyc_status='approved'
    AND EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id AND r.is_active JOIN public.role_permissions rp ON rp.role_id=r.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=u.id AND ur.revoked_at IS NULL AND pm.code='listing.create')
    AND NOT EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('listing_block','account_suspension') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL)
  FOR UPDATE OF p;
  IF NOT FOUND THEN RAISE EXCEPTION 'manager_required' USING ERRCODE='42501'; END IF;

  SELECT * INTO l FROM public.listings WHERE id=p_listing AND manager_party_id=pid AND deleted_at IS NULL FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
  IF jsonb_typeof(p_plan) IS DISTINCT FROM 'object' OR octet_length(p_plan::text)>1048576 OR coalesce(p_plan->>'version','') !~ '^[0-9]{1,10}$' THEN RAISE EXCEPTION 'invalid_plan' USING ERRCODE='22023'; END IF;
  IF l.status<>'draft' OR l.version IS DISTINCT FROM (p_plan->>'version')::bigint THEN RAISE EXCEPTION 'stale_draft' USING ERRCODE='40001'; END IF;
  IF coalesce(length(btrim(p_plan->>'name')),0) NOT BETWEEN 1 AND 200 OR coalesce(length(btrim(p_plan->>'buyerName')),0) NOT BETWEEN 1 AND 200 OR coalesce(p_plan->>'managerCapitalPct','') !~ '^[0-9]{1,2}$' OR coalesce(p_plan->>'investorProfitPct','') !~ '^[0-9]{1,2}$' OR coalesce(p_plan->>'minimumInvestmentCents','') !~ '^(0|[1-9][0-9]{0,11})$' THEN RAISE EXCEPTION 'invalid_plan' USING ERRCODE='22023'; END IF;

  origin:=(p_plan->>'originCountryId')::uuid; dest:=(p_plan->>'destinationCountryId')::uuid; buyer:=(p_plan->>'buyerCountryId')::uuid; cat:=(p_plan->>'categoryId')::uuid; ruleid:=(p_plan->>'financialRuleVersionId')::uuid;
  IF origin=dest THEN RAISE EXCEPTION 'same_country' USING ERRCODE='23514'; END IF;
  IF EXISTS(SELECT 1 FROM unnest(ARRAY[origin,dest,buyer]) x(id) WHERE NOT EXISTS(SELECT 1 FROM public.countries c WHERE c.id=x.id AND c.is_active)) THEN RAISE EXCEPTION 'invalid_country' USING ERRCODE='23514'; END IF;
  IF p_plan ? 'supplierCountryId' AND nullif(p_plan->>'supplierCountryId','') IS NOT NULL THEN
    supplier_country := (p_plan->>'supplierCountryId')::uuid;
    IF NOT EXISTS(SELECT 1 FROM public.countries c WHERE c.id=supplier_country AND c.is_active) THEN RAISE EXCEPTION 'invalid_country' USING ERRCODE='23514'; END IF;
  END IF;
  IF NOT EXISTS(SELECT 1 FROM public.product_categories WHERE id=cat AND is_active) THEN RAISE EXCEPTION 'invalid_category' USING ERRCODE='23514'; END IF;
  IF NOT EXISTS(SELECT 1 FROM public.financial_rule_versions WHERE id=ruleid AND code='listing_settlement' AND status IN ('draft','approved')) THEN RAISE EXCEPTION 'invalid_rule' USING ERRCODE='23514'; END IF;
  IF jsonb_typeof(p_plan->'shipments') IS DISTINCT FROM 'array' OR jsonb_typeof(p_plan->'documentVersionIds') IS DISTINCT FROM 'array' THEN RAISE EXCEPTION 'invalid_plan' USING ERRCODE='22023'; END IF;
  IF is_single AND jsonb_array_length(p_plan->'shipments') <> 1 THEN RAISE EXCEPTION 'invalid_plan' USING ERRCODE='22023'; END IF;
  IF jsonb_array_length(p_plan->'shipments') NOT BETWEEN 1 AND 20 OR jsonb_array_length(p_plan->'documentVersionIds')>20 THEN RAISE EXCEPTION 'invalid_plan' USING ERRCODE='22023'; END IF;

  FOR sh IN SELECT value FROM jsonb_array_elements(p_plan->'shipments') LOOP
    IF coalesce(length(btrim(sh->>'name')),0) NOT BETWEEN 1 AND 200 OR length(sh->>'containerDescription')>200 OR coalesce(sh->>'startDays','') !~ '^[0-9]{1,3}$' OR coalesce(sh->>'goodsCostCents','') !~ '^[1-9][0-9]{0,11}$' OR coalesce(sh->>'saleCents','') !~ '^[1-9][0-9]{0,11}$' OR jsonb_typeof(sh->'items') IS DISTINCT FROM 'array' OR jsonb_typeof(sh->'steps') IS DISTINCT FROM 'array' THEN RAISE EXCEPTION 'invalid_shipment_amount' USING ERRCODE='22023'; END IF;
    IF is_single AND ((sh->>'startDays')::integer <> 0 OR jsonb_array_length(sh->'items') <> 1) THEN RAISE EXCEPTION 'invalid_plan' USING ERRCODE='22023'; END IF;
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

  -- Preserve template pinning for legacy pinned drafts; ADR 0027 unpinned drafts may edit steps freely
  -- as long as Stages 1-5 remain covered.
  IF NOT is_unpinned AND EXISTS(
    SELECT 1 FROM public.listing_versions lv JOIN public.shipments old_sh ON old_sh.listing_version_id=lv.id
    JOIN public.shipment_steps old_st ON old_st.shipment_id=old_sh.id
    WHERE lv.listing_id=l.id AND lv.revision=l.current_revision AND old_st.template_item_id IS NOT NULL
      AND lower(p_plan #>> ARRAY['shipments',(old_sh.shipment_number-1)::text,'steps',(old_st.sequence_no-1)::text,'templateItemId']) IS DISTINCT FROM old_st.template_item_id::text
  ) THEN RAISE EXCEPTION 'template_pin_changed' USING ERRCODE='23514'; END IF;

  rev:=l.current_revision+1;
  INSERT INTO public.listing_versions(listing_id,revision,name,category_id,origin_country_id,destination_country_id,manager_capital_pct,investor_profit_pct,minimum_investment_cents,funding_target_cents,expected_sale_cents,cycle_days,financial_rule_version_id,terms_snapshot,created_by)
  VALUES(l.id,rev,p_plan->>'name',cat,origin,dest,(p_plan->>'managerCapitalPct')::integer,(p_plan->>'investorProfitPct')::integer,minval,target,sale,cycle,ruleid,
    jsonb_build_object('source','manager_draft','planVersion',CASE WHEN is_single THEN 2 ELSE 1 END,'singleContainer',is_single,'unpinned',is_unpinned),p_actor)
  RETURNING id INTO v;

  UPDATE public.listings SET current_revision=rev,version=version+1 WHERE id=l.id;
  INSERT INTO public.listing_parties(listing_version_id,role_code,party_id) VALUES(v,'manager',pid);
  INSERT INTO public.listing_parties(listing_version_id,role_code,counterparty_name,country_id) VALUES(v,'buyer',p_plan->>'buyerName',buyer);
  IF p_plan ? 'supplierName' AND nullif(btrim(p_plan->>'supplierName'),'') IS NOT NULL THEN
    INSERT INTO public.listing_parties(listing_version_id,role_code,counterparty_name,country_id)
    VALUES(v,'supplier',btrim(p_plan->>'supplierName'),supplier_country);
  END IF;

  FOR sh IN SELECT value FROM jsonb_array_elements(p_plan->'shipments') LOOP
    i:=i+1; j:=0;
    INSERT INTO public.shipments(
      listing_version_id,shipment_number,name,planned_start_days,expected_goods_cost_cents,expected_sale_cents,container_description,
      product_name,hs_code,grade_spec,container_type,temperature_handling,incoterm,port_of_loading,port_of_discharge,packaging,required_certificates
    ) VALUES(
      v,i,sh->>'name',(sh->>'startDays')::integer,(sh->>'goodsCostCents')::bigint,(sh->>'saleCents')::bigint,sh->>'containerDescription',
      nullif(btrim(sh->>'productName'),''),nullif(btrim(sh->>'hsCode'),''),nullif(btrim(sh->>'gradeSpec'),''),
      nullif(btrim(sh->>'containerType'),''),nullif(btrim(sh->>'temperatureHandling'),''),nullif(btrim(sh->>'incoterm'),''),
      nullif(btrim(sh->>'portOfLoading'),''),nullif(btrim(sh->>'portOfDischarge'),''),nullif(btrim(sh->>'packaging'),''),
      nullif(btrim(sh->>'requiredCertificates'),'')
    ) RETURNING id INTO sid;

    FOR item IN SELECT value FROM jsonb_array_elements(sh->'items') LOOP
      INSERT INTO public.shipment_items(shipment_id,description,quantity,unit) VALUES(sid,item->>'description',(item->>'quantity')::numeric,item->>'unit');
    END LOOP;

    FOR st IN SELECT value FROM jsonb_array_elements(sh->'steps') LOOP
      j:=j+1; stageid:=NULL;
      IF st ? 'stageNo' THEN SELECT id INTO STRICT stageid FROM public.shipment_stages WHERE stage_no=(st->>'stageNo')::integer; END IF;
      pin_id:=NULL;
      IF NOT is_unpinned AND st ? 'templateItemId' THEN
        IF jsonb_typeof(st->'templateItemId') IS DISTINCT FROM 'string' THEN RAISE EXCEPTION 'invalid_template_pin' USING ERRCODE='23514'; END IF;
        pin_id:=(st->>'templateItemId')::uuid;
        SELECT t.status,it.name,it.planned_duration_days,it.stage_id,it.verification_required INTO pin
        FROM public.step_template_items it JOIN public.step_templates t ON t.id=it.template_id
        WHERE it.id=pin_id FOR SHARE OF t,it;
        IF NOT FOUND THEN RAISE EXCEPTION 'invalid_template_pin' USING ERRCODE='23514'; END IF;
        SELECT old_st.* INTO previous_pin FROM public.listing_versions lv
        JOIN public.shipments old_sh ON old_sh.listing_version_id=lv.id JOIN public.shipment_steps old_st ON old_st.shipment_id=old_sh.id
        WHERE lv.listing_id=l.id AND lv.revision=l.current_revision AND old_sh.shipment_number=i AND old_st.sequence_no=j AND old_st.template_item_id=pin_id;
        IF FOUND THEN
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
      INSERT INTO public.shipment_steps(shipment_id,template_item_id,sequence_no,name,owner_kind,planned_duration_days,planned_cost_cents,stage_id,verification_required)
      VALUES(sid,pin_id,j,st->>'name',st->>'ownerKind',(st->>'durationDays')::integer,(st->>'costCents')::bigint,stageid,(st->>'verificationRequired')::boolean)
      RETURNING id INTO stid;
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
  INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','listing.plan_saved','listing',l.id,jsonb_build_object('revision',rev,'singleContainer',is_single,'unpinned',is_unpinned));
  RETURN jsonb_build_object('id',l.id,'revision',rev,'version',l.version+1,'totals',jsonb_build_object('target',target::text,'sale',sale::text,'cycle',cycle,'gross',(sale-target)::text));
END $$;

GRANT SELECT (investor_visible) ON public.document_links TO shehnat_api_trade;

GRANT EXECUTE ON FUNCTION
  public.listing_route_step_suggestion(uuid,uuid,uuid,uuid),
  public.trade_delete_listing_draft(uuid,uuid,integer),
  public.trade_save_listing_stage_dates(uuid,uuid,integer,jsonb),
  public.trade_link_listing_document(uuid,uuid,integer,uuid,text,boolean),
  public.investor_listing_documents(uuid,uuid)
TO shehnat_api_trade;

COMMIT;
