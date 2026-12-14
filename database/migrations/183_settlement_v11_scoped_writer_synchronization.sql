BEGIN;
SET LOCAL search_path=public,pg_catalog;
-- 169: transaction-scoped, listing-specific write exclusion for ordinary
-- v1.1 settlement. Keep the verified 168 global fallback as default until
-- the per-listing mode has completed the full writer acceptance matrix.
INSERT INTO public.system_settings(key,value,value_type,category,is_editable)
 VALUES('finance.v11_scoped_settlement_locking_enabled','false','boolean','finance',false);

CREATE FUNCTION public.v11_scoped_settlement_locking_enabled() RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT coalesce((SELECT value='true'::jsonb FROM public.system_settings WHERE key='finance.v11_scoped_settlement_locking_enabled'),false)
$$;
REVOKE ALL ON FUNCTION public.v11_scoped_settlement_locking_enabled() FROM PUBLIC,shehnat_api_trade;

-- Distinct lock namespace from ledger idempotency keys. Shared barriers do
-- not serialize existing writers with each other; their domain/ledger locks
-- remain unchanged. Exclusive settlement barrier conflicts with all relevant
-- source writes. A hash collision can only cause conservative contention.
CREATE FUNCTION public.v11_listing_writer_key(p_listing uuid) RETURNS bigint
LANGUAGE sql IMMUTABLE STRICT SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT hashtextextended('shehnat:v11:listing-writer:'||p_listing::text,169)
$$;
REVOKE ALL ON FUNCTION public.v11_listing_writer_key(uuid) FROM PUBLIC,shehnat_api_trade;

-- Resolve existing immutable FK paths, not a caller-provided listing claim.
-- Ordinary source tables and typed correction, shortfall and recovery records
-- use the same barrier. Global mutable rule/config/evidence/authority tables are
-- separately protected by compatible SHARE table locks during execution.
CREATE FUNCTION public.v11_resolve_writer_listing(p_table text,p_row jsonb) RETURNS uuid
LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE lid uuid; sid uuid; vid uuid; sale_id_v uuid; diagnostic uuid; account_row public.ledger_accounts%ROWTYPE;
BEGIN
 IF p_table='listings' THEN lid:=(p_row->>'id')::uuid;
 ELSIF p_table='listing_versions' OR p_table IN ('funding_requests','contributions','contribution_refunds','listing_cancellations','expense_overrun_requests','listing_expense_retention_commitments','settlement_diagnostic_revisions','settlement_preparation_evidence','settlement_v11_financial_decisions','settlement_v11_execution_receipts','settlements','settlement_versions','settlement_allocations') THEN lid:=(p_row->>'listing_id')::uuid;
 ELSIF p_table IN ('listing_parties','listing_shareholder_approvals','shipments') THEN vid:=(p_row->>'listing_version_id')::uuid;
 ELSIF p_table IN ('shipment_steps','shipment_stage_history','shipment_execution_runs','shipment_expenses','shipment_sales','shipment_sale_receipts','shipment_sale_evidence','shipment_resolutions','shipment_incident_reports','shipment_plan_changes') THEN sid:=(p_row->>'shipment_id')::uuid;
 ELSIF p_table IN ('settlement_preparation_evidence_reviews','settlement_expense_liability_evidence','settlement_v11_allocation_candidates','settlement_v11_candidate_reviews') THEN diagnostic:=(p_row->>'diagnostic_id')::uuid;
 ELSIF p_table IN ('shipment_receipt_requests','shipment_sale_shortfalls','sale_payment_exceptions') THEN sale_id_v:=(p_row->>'sale_id')::uuid;
 ELSIF p_table IN ('settlement_v11_recovery_receipt_requests','settlement_v11_recovery_receipts') THEN
  SELECT listing_id INTO STRICT lid FROM public.settlements WHERE id=(p_row->>'settlement_id')::uuid;
 ELSIF p_table IN ('settlement_v11_correction_candidates','settlement_v11_late_recovery_candidates') THEN
  SELECT listing_id INTO STRICT lid FROM public.settlements WHERE id=(p_row->>'settlement_id')::uuid;
 ELSIF p_table IN ('settlement_v11_correction_reviews','settlement_v11_recoverables') THEN
  SELECT s.listing_id INTO STRICT lid FROM public.settlement_v11_correction_candidates c JOIN public.settlements s ON s.id=c.settlement_id
  WHERE c.adjustment_id=(p_row->>'adjustment_id')::uuid;
 ELSIF p_table IN ('settlement_v11_late_recovery_approvals','settlement_v11_late_recovery_executions') THEN
  SELECT s.listing_id INTO STRICT lid FROM public.settlement_v11_late_recovery_candidates c JOIN public.settlements s ON s.id=c.settlement_id
  WHERE c.receipt_id=(p_row->>'receipt_id')::uuid;
 ELSIF p_table='settlement_v11_recovery_receipt_identities' THEN
  IF p_row->>'legacy_receipt_id' IS NOT NULL THEN
   SELECT shipment_id INTO STRICT sid FROM public.shipment_sale_receipts WHERE id=(p_row->>'legacy_receipt_id')::uuid;
  ELSE
   SELECT s.listing_id INTO STRICT lid FROM public.settlement_v11_recovery_receipts r JOIN public.settlements s ON s.id=r.settlement_id
   WHERE r.id=(p_row->>'recovery_receipt_id')::uuid;
  END IF;
 ELSIF p_table='settlement_v11_shortfall_sources' THEN
  lid:=(p_row->>'listing_id')::uuid;
  SELECT sale_id INTO STRICT sale_id_v FROM public.shipment_sale_shortfalls WHERE id=(p_row->>'shortfall_id')::uuid;
  IF NOT EXISTS(SELECT 1 FROM public.shipment_sales x JOIN public.shipments h ON h.id=x.shipment_id JOIN public.listing_versions v ON v.id=h.listing_version_id
   WHERE x.id=sale_id_v AND v.listing_id=lid) THEN RAISE EXCEPTION 'shortfall writer listing mismatch' USING ERRCODE='23514'; END IF;
 ELSIF p_table='settlement_v11_shortfall_source_reviews' THEN
  SELECT listing_id INTO STRICT lid FROM public.settlement_v11_shortfall_sources
  WHERE shortfall_id=(p_row->>'shortfall_id')::uuid AND source_hash=p_row->>'source_hash';
 ELSIF p_table='ledger_entries' THEN
  SELECT * INTO STRICT account_row FROM public.ledger_accounts WHERE id=(p_row->>'account_id')::uuid;
  IF account_row.kind<>'escrow' THEN RETURN NULL; END IF;
  lid:=account_row.listing_id;
 ELSIF p_table='expense_payments' THEN
  SELECT shipment_id INTO STRICT sid FROM public.shipment_expenses WHERE id=(p_row->>'expense_id')::uuid;
 ELSIF p_table='sale_proceeds_utilizations' THEN
  -- Existing proceeds guard requires source and target in the same listing.
  SELECT shipment_id INTO STRICT sid FROM public.shipment_sale_receipts WHERE id=(p_row->>'receipt_id')::uuid;
  IF NOT EXISTS(SELECT 1 FROM public.shipment_expenses e JOIN public.shipments target ON target.id=e.shipment_id
   JOIN public.shipments source ON source.id=sid AND source.listing_version_id=target.listing_version_id
   WHERE e.id=(p_row->>'target_expense_id')::uuid) THEN RAISE EXCEPTION 'proceeds writer listing mismatch' USING ERRCODE='23514'; END IF;
 ELSIF p_table='sale_external_payment_registry' THEN
  SELECT shipment_id INTO STRICT sid FROM public.shipment_sale_receipts WHERE id=(p_row->>'receipt_id')::uuid;
 ELSIF p_table='external_incoming_payment_claims' THEN
  IF p_row->>'source_kind'='wallet_topup' THEN RETURN NULL;
  ELSIF p_row->>'source_kind'='shipment_receipt' THEN
   -- The historical polymorphic claim registry has no source FK. Preserve
   -- opaque claims (including existing bank-collision fixtures), but never
   -- interpret one as verified receipt evidence. The trigger takes a global
   -- maintenance barrier for unresolved claim identity.
   SELECT shipment_id INTO sid FROM public.shipment_sale_receipts WHERE id=(p_row->>'source_id')::uuid;
   IF NOT FOUND THEN RETURN NULL; END IF;
  ELSIF p_row->>'source_kind'='settlement_late_recovery_receipt' THEN
   SELECT s.listing_id INTO STRICT lid FROM public.settlement_v11_recovery_receipts r JOIN public.settlements s ON s.id=r.settlement_id WHERE r.id=(p_row->>'source_id')::uuid;
  ELSE RAISE EXCEPTION 'unknown incoming payment writer scope' USING ERRCODE='23514'; END IF;
 ELSIF p_table='sale_payment_exception_verifications' THEN
  SELECT sale_id INTO STRICT sale_id_v FROM public.shipment_receipt_requests WHERE id=(p_row->>'request_id')::uuid;
 ELSIF p_table='shipment_amendment_requests' THEN
  SELECT shipment_id INTO STRICT sid FROM public.shipment_plan_changes WHERE id=(p_row->>'change_id')::uuid;
 ELSIF p_table='shipment_change_events' THEN
  IF p_row->>'amendment_id' IS NOT NULL THEN
   SELECT shipment_id INTO STRICT sid FROM public.shipment_plan_changes WHERE id=(p_row->>'amendment_id')::uuid;
  ELSE
   SELECT shipment_id INTO STRICT sid FROM public.shipment_incident_reports WHERE id=(p_row->>'incident_id')::uuid;
  END IF;
 ELSIF p_table='shipment_step_requirements' THEN
  SELECT shipment_id INTO STRICT sid FROM public.shipment_steps WHERE id=(p_row->>'step_id')::uuid;
 ELSIF p_table='settlement_distributions' THEN
  SELECT listing_id INTO STRICT lid FROM public.settlement_versions WHERE id=(p_row->>'settlement_version_id')::uuid;
 ELSE RAISE EXCEPTION 'unclassified settlement writer table' USING ERRCODE='23514'; END IF;
 IF diagnostic IS NOT NULL THEN SELECT listing_id INTO STRICT lid FROM public.settlement_diagnostic_revisions WHERE id=diagnostic; END IF;
 IF sale_id_v IS NOT NULL THEN SELECT shipment_id INTO STRICT sid FROM public.shipment_sales WHERE id=sale_id_v; END IF;
 IF sid IS NOT NULL THEN SELECT listing_version_id INTO STRICT vid FROM public.shipments WHERE id=sid; END IF;
 IF vid IS NOT NULL THEN SELECT listing_id INTO STRICT lid FROM public.listing_versions WHERE id=vid; END IF;
 IF lid IS NULL THEN RAISE EXCEPTION 'unresolved financial writer listing' USING ERRCODE='23514'; END IF;
 RETURN lid;
END $$;
REVOKE ALL ON FUNCTION public.v11_resolve_writer_listing(text,jsonb) FROM PUBLIC,shehnat_api_trade;

-- BEFORE row triggers cover existing command writers and direct privileged
-- source DML. Fail-fast acquisition avoids waiting on an advisory lock after
-- a legacy writer has taken a child/account lock. Preserve all old triggers.
-- Trigger-only owner rights are needed for restricted-runtime FK lookup;
-- do not grant direct execution or table access.
CREATE FUNCTION public.v11_guard_listing_writer() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE before_id uuid; after_id uuid; scope_id uuid;
BEGIN
 IF TG_TABLE_SCHEMA<>'public' THEN RAISE EXCEPTION 'invalid writer trigger schema'; END IF;
 IF TG_OP<>'INSERT' THEN before_id:=public.v11_resolve_writer_listing(TG_TABLE_NAME,to_jsonb(OLD)); END IF;
 IF TG_OP<>'DELETE' THEN after_id:=public.v11_resolve_writer_listing(TG_TABLE_NAME,to_jsonb(NEW)); END IF;
 -- Opaque shipment claims have no listing identity. Exclude every scoped
 -- settlement while such a claim is being written, using the same
 -- transaction-scoped maintenance barrier as TRUNCATE. This is conservative
 -- and does not change claim uniqueness, provenance or receipt validation.
 IF TG_TABLE_NAME='external_incoming_payment_claims' THEN
  IF (TG_OP<>'INSERT' AND before_id IS NULL AND to_jsonb(OLD)->>'source_kind'='shipment_receipt')
   OR (TG_OP<>'DELETE' AND after_id IS NULL AND to_jsonb(NEW)->>'source_kind'='shipment_receipt') THEN
   IF NOT pg_try_advisory_xact_lock(hashtextextended('shehnat:v11:writer-truncate',169)) THEN
    RAISE EXCEPTION 'unresolved incoming payment writer busy' USING ERRCODE='55P03';
   END IF;
  END IF;
 END IF;
 FOR scope_id IN SELECT DISTINCT x FROM unnest(ARRAY[before_id,after_id]) x WHERE x IS NOT NULL ORDER BY x LOOP
  IF NOT pg_try_advisory_xact_lock_shared(public.v11_listing_writer_key(scope_id)) THEN
   RAISE EXCEPTION 'listing financial writer busy' USING ERRCODE='55P03';
  END IF;
 END LOOP;
 IF TG_OP='DELETE' THEN RETURN OLD; END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.v11_guard_listing_writer() FROM PUBLIC,shehnat_api_trade;

-- TRUNCATE is not row DML. Prevent a privileged truncate from crossing a
-- scoped execution without imposing a new unconditional maintenance ban.
CREATE FUNCTION public.v11_guard_writer_truncate() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF NOT pg_try_advisory_xact_lock(hashtextextended('shehnat:v11:writer-truncate',169)) THEN
  RAISE EXCEPTION 'settlement source maintenance busy' USING ERRCODE='55P03';
 END IF;
 RETURN NULL;
END $$;
REVOKE ALL ON FUNCTION public.v11_guard_writer_truncate() FROM PUBLIC,shehnat_api_trade;
DO $$
DECLARE tab text;
BEGIN
 FOREACH tab IN ARRAY ARRAY['listings','listing_versions','ledger_entries','expense_payments','sale_proceeds_utilizations','sale_external_payment_registry','external_incoming_payment_claims','sale_payment_exception_verifications','shipment_amendment_requests','shipment_change_events','shipment_step_requirements','settlement_distributions','funding_requests','contributions','contribution_refunds','listing_cancellations','expense_overrun_requests','listing_expense_retention_commitments','settlement_diagnostic_revisions','settlement_preparation_evidence','settlement_v11_financial_decisions','settlement_v11_execution_receipts','settlements','settlement_versions','settlement_allocations','listing_parties','listing_shareholder_approvals','shipments','shipment_steps','shipment_stage_history','shipment_execution_runs','shipment_expenses','shipment_sales','shipment_sale_receipts','shipment_sale_evidence','shipment_resolutions','shipment_incident_reports','shipment_plan_changes','settlement_preparation_evidence_reviews','settlement_expense_liability_evidence','settlement_v11_allocation_candidates','settlement_v11_candidate_reviews','shipment_receipt_requests','shipment_sale_shortfalls','sale_payment_exceptions','settlement_v11_recovery_receipt_requests','settlement_v11_recovery_receipts','settlement_v11_correction_candidates','settlement_v11_correction_reviews','settlement_v11_recoverables','settlement_v11_late_recovery_candidates','settlement_v11_late_recovery_approvals','settlement_v11_late_recovery_executions','settlement_v11_recovery_receipt_identities','settlement_v11_shortfall_sources','settlement_v11_shortfall_source_reviews'] LOOP
  EXECUTE format('CREATE TRIGGER a_v11_listing_writer BEFORE INSERT OR UPDATE OR DELETE ON public.%I FOR EACH ROW EXECUTE FUNCTION public.v11_guard_listing_writer()',tab);
  EXECUTE format('CREATE TRIGGER a_v11_writer_truncate BEFORE TRUNCATE ON public.%I FOR EACH STATEMENT EXECUTE FUNCTION public.v11_guard_writer_truncate()',tab);
 END LOOP;
END $$;

CREATE FUNCTION public.lock_v11_listing_settlement_sources(p_listing uuid) RETURNS void
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp SET lock_timeout='1s' AS $$
DECLARE tab text;
BEGIN
 IF current_setting('transaction_isolation')<>'read committed' OR p_listing IS NULL THEN
  RAISE EXCEPTION 'scoped settlement requires listing and READ COMMITTED' USING ERRCODE='25001';
 END IF;
 IF NOT pg_try_advisory_xact_lock_shared(hashtextextended('shehnat:v11:writer-truncate',169))
 OR NOT pg_try_advisory_xact_lock(public.v11_listing_writer_key(p_listing)) THEN
  RAISE EXCEPTION 'listing settlement source busy' USING ERRCODE='55P03';
 END IF;
 -- Global metadata has no single listing identity. Compatible SHARE locks
 -- prevent concurrent mutation while allowing multiple scoped executors.
 -- Account identity is immutable, but new account creation can change
 -- destination resolution. Ledger entry/header writes remain scoped by
 -- their escrow entry and immutable posted-header invariant.
 FOR tab IN SELECT unnest(ARRAY['approval_requests','approval_subjects','document_versions','documents',
 'financial_rule_versions','ledger_accounts','permissions','role_permissions','roles','shipment_stages',
 'system_settings','user_roles','users']::text[]) ORDER BY 1 LOOP
  EXECUTE format('LOCK TABLE public.%I IN SHARE MODE NOWAIT',tab);
 END LOOP;
END $$;
REVOKE ALL ON FUNCTION public.lock_v11_listing_settlement_sources(uuid) FROM PUBLIC,shehnat_api_trade;

CREATE FUNCTION public.lock_v11_general_settlement_sources_for(p_diagnostic uuid) RETURNS void
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE lid uuid;
BEGIN
 IF public.v11_scoped_settlement_locking_enabled() THEN
  SELECT listing_id INTO STRICT lid FROM public.settlement_v11_financial_decisions WHERE diagnostic_id=p_diagnostic;
  PERFORM public.lock_v11_listing_settlement_sources(lid);
  IF NOT public.v11_scoped_settlement_locking_enabled() THEN
   RAISE EXCEPTION 'settlement locking mode changed' USING ERRCODE='40001';
  END IF;
 ELSE
  -- Retain the complete verified fallback until scoped acceptance is green.
  PERFORM public.lock_v11_general_settlement_sources();
 END IF;
END $$;
REVOKE ALL ON FUNCTION public.lock_v11_general_settlement_sources_for(uuid) FROM PUBLIC,shehnat_api_trade;

-- Additive alteration; retain every other byte of the verified 168 command.
DO $$
DECLARE src text; anchor text:='PERFORM public.lock_v11_general_settlement_sources();';
BEGIN
 src:=pg_get_functiondef('public.execute_v11_general_settlement(uuid,uuid,text,text)'::regprocedure);
 IF (length(src)-length(replace(src,anchor,'')))/length(anchor)<>1 THEN
  RAISE EXCEPTION 'settlement executor lock anchor changed; reconcile';
 END IF;
 EXECUTE replace(src,anchor,'PERFORM public.lock_v11_general_settlement_sources_for(p_diagnostic);');
END $$;

-- Internal READ COMMITTED reconstruction under the same writer exclusion.
-- Public preview and approval retain their consistent transaction contract.
CREATE FUNCTION public.v11_locked_shortfall_source(p_actor uuid,p_listing uuid,p_shortfall uuid)
RETURNS jsonb LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE l public.listings%ROWTYPE; f public.shipment_sale_shortfalls%ROWTYPE;
 sale public.shipment_sales%ROWTYPE; sh public.shipments%ROWTYPE;
 doc_hash text; receipts jsonb; cash numeric; recon jsonb; body jsonb;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF current_setting('transaction_isolation')<>'read committed'
 THEN RAISE EXCEPTION 'shortfall execution requires READ COMMITTED' USING ERRCODE='25001'; END IF;
 SELECT * INTO STRICT l FROM public.listings WHERE id=p_listing;
 SELECT * INTO STRICT f FROM public.shipment_sale_shortfalls WHERE id=p_shortfall;
 SELECT * INTO STRICT sale FROM public.shipment_sales WHERE id=f.sale_id;
 SELECT * INTO STRICT sh FROM public.shipments WHERE id=sale.shipment_id;
 IF l.status<>'live' OR l.approved_version_id IS DISTINCT FROM sh.listing_version_id
 OR sale.status<>'confirmed' OR sale.sale_kind<>'original'
 OR f.status<>'approved' OR f.decided_by IS NULL OR f.decided_at IS NULL
 OR f.decided_by=f.requested_by OR f.sale_version<>sale.version
 OR f.receipt_snapshot_cents+f.amount_cents<>sale.amount_cents
 OR EXISTS(SELECT 1 FROM public.shipment_receipt_requests q WHERE q.sale_id=sale.id AND q.status IN ('pending','returned'))
 THEN RAISE EXCEPTION 'approved original shortfall source required' USING ERRCODE='23514'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.listing_versions v JOIN public.financial_rule_versions r ON r.id=v.financial_rule_version_id
 WHERE v.id=l.approved_version_id AND r.status='approved' AND r.calculation_version='SHEHNAT-FBR-001-v1.1'
 AND r.parameters->>'policy'='SHEHNAT-FBR-001-v1.1' AND r.effective_from<=transaction_timestamp()
 AND (r.effective_to IS NULL OR r.effective_to>transaction_timestamp()))
 THEN RAISE EXCEPTION 'approved pinned v1.1 rule required' USING ERRCODE='55000'; END IF;
 SELECT dv.sha256::text INTO doc_hash FROM public.shipment_sale_evidence e
 JOIN public.document_versions dv ON dv.id=e.document_version_id
 JOIN public.documents d ON d.id=dv.document_id
 WHERE e.shipment_id=sh.id AND e.purpose='sale_shortfall' AND dv.id=f.evidence_version_id
 AND dv.scan_status='clean' AND d.status='active' AND d.document_type='sale_shortfall';
 IF doc_hash IS NULL THEN RAISE EXCEPTION 'clean scoped shortfall evidence required' USING ERRCODE='23514'; END IF;
 SELECT coalesce(jsonb_agg(public.v11_legacy_recovery_receipt_source(r.id) ORDER BY r.id),'[]'::jsonb)
 INTO receipts FROM (SELECT id FROM public.shipment_sale_receipts WHERE sale_id=sale.id ORDER BY id LIMIT 5001) r;
 SELECT coalesce(sum((x->>'amountCents')::numeric),0) INTO cash FROM jsonb_array_elements(receipts) x;
 IF jsonb_array_length(receipts) NOT BETWEEN 1 AND 5000 OR cash IS DISTINCT FROM f.receipt_snapshot_cents::numeric
 THEN RAISE EXCEPTION 'shortfall receipt snapshot mismatch' USING ERRCODE='40001'; END IF;
 recon:=public.sale_listing_reconciliation(p_actor,l.id);
 IF recon->'preconditionsSatisfied' IS DISTINCT FROM 'true'::jsonb OR recon->>'reconciliationStatus' IS DISTINCT FROM 'matched'
 THEN RAISE EXCEPTION 'shortfall listing reconciliation incomplete' USING ERRCODE='23514'; END IF;
 body:=jsonb_build_object('listingId',l.id,'listingVersionId',l.approved_version_id,'listingVersion',l.version,
 'shipmentId',sh.id,'saleId',sale.id,'saleVersion',sale.version,'shortfallId',f.id,'invoiceCents',sale.amount_cents::text,
 'receivedCents',cash::text,'shortfallCents',f.amount_cents::text,'requestedBy',f.requested_by,'decidedBy',f.decided_by,
 'decidedAt',f.decided_at,'evidenceVersionId',f.evidence_version_id,'evidenceSha256',doc_hash,'receipts',receipts,
 'reconciliation',recon,'financialApproval',false,'postingAuthorized',false,'sourceFrozen',false);
 RETURN jsonb_build_object('source',body,'sourceHash',encode(sha256(convert_to(body::text,'UTF8')),'hex'));
END $$;
REVOKE ALL ON FUNCTION public.v11_locked_shortfall_source(uuid,uuid,uuid) FROM PUBLIC,shehnat_api_trade;
CREATE FUNCTION public.v11_locked_shortfall_preview(p_actor uuid,p_diagnostic uuid,p_candidate_hash text,p_shortfall uuid,p_source_hash text) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE d public.settlement_diagnostic_revisions%ROWTYPE; x public.settlement_v11_allocation_candidates%ROWTYPE;
 p public.settlement_preparation_evidence%ROWTYPE; e public.settlement_expense_liability_evidence%ROWTYPE;
 l public.listings%ROWTYPE; ss public.settlement_v11_shortfall_sources%ROWTYPE; sr public.settlement_v11_shortfall_source_reviews%ROWTYPE;
 fresh jsonb; live_source jsonb; calc jsonb; plan jsonb; body jsonb; reviewer uuid; prep_reviewer uuid;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF current_setting('transaction_isolation')<>'read committed'
 THEN RAISE EXCEPTION 'shortfall execution requires READ COMMITTED' USING ERRCODE='25001'; END IF;
 PERFORM public.lock_v11_general_settlement_sources_for(p_diagnostic);
 IF p_candidate_hash IS NULL OR p_candidate_hash !~ '^[0-9a-f]{64}$' OR p_source_hash IS NULL OR p_source_hash !~ '^[0-9a-f]{64}$'
 THEN RAISE EXCEPTION 'invalid shortfall preview digest' USING ERRCODE='22023'; END IF;
 SELECT * INTO STRICT d FROM public.settlement_diagnostic_revisions WHERE id=p_diagnostic;
 SELECT * INTO STRICT l FROM public.listings WHERE id=d.listing_id FOR UPDATE;
 SELECT * INTO STRICT x FROM public.settlement_v11_allocation_candidates WHERE diagnostic_id=d.id;
 SELECT * INTO STRICT p FROM public.settlement_preparation_evidence WHERE diagnostic_id=d.id;
 SELECT * INTO STRICT e FROM public.settlement_expense_liability_evidence WHERE diagnostic_id=d.id;
 IF x.maker_id=p_actor OR x.maker_id<>d.captured_by
 THEN RAISE EXCEPTION 'independent shortfall preview reviewer required' USING ERRCODE='42501'; END IF;
 IF x.candidate_hash IS DISTINCT FROM p_candidate_hash THEN RAISE EXCEPTION 'shortfall preview candidate mismatch' USING ERRCODE='40001'; END IF;
 SELECT * INTO ss FROM public.settlement_v11_shortfall_sources WHERE shortfall_id=p_shortfall AND source_hash=p_source_hash;
 IF NOT FOUND OR ss.listing_id IS DISTINCT FROM l.id OR ss.listing_version_id IS DISTINCT FROM d.listing_version_id
 THEN RAISE EXCEPTION 'shortfall preview source mismatch' USING ERRCODE='40001'; END IF;
 SELECT * INTO sr FROM public.settlement_v11_shortfall_source_reviews WHERE shortfall_id=p_shortfall AND source_hash=p_source_hash;
 IF NOT FOUND OR sr.disposition<>'evidence_examined' OR sr.reviewer_id=ss.maker_id
 THEN RAISE EXCEPTION 'independently examined shortfall source required' USING ERRCODE='42501'; END IF;
 PERFORM public.treasury_require_permission(sr.reviewer_id);
 live_source:=public.v11_locked_shortfall_source(p_actor,l.id,p_shortfall);
 IF live_source->>'sourceHash' IS DISTINCT FROM p_source_hash OR live_source->'source' IS DISTINCT FROM ss.source
 THEN RAISE EXCEPTION 'shortfall preview source changed' USING ERRCODE='40001'; END IF;
 SELECT reviewer_id INTO reviewer FROM public.settlement_v11_candidate_reviews WHERE diagnostic_id=d.id AND candidate_hash=p_candidate_hash AND disposition='calculation_checked';
 SELECT reviewed_by INTO prep_reviewer FROM public.settlement_preparation_evidence_reviews WHERE diagnostic_id=d.id AND evidence_hash=p.evidence_hash AND disposition='examined';
 IF reviewer IS NULL OR prep_reviewer IS NULL OR reviewer=x.maker_id OR prep_reviewer=x.maker_id
 THEN RAISE EXCEPTION 'independent source and calculation reviews required' USING ERRCODE='42501'; END IF;
 PERFORM public.treasury_require_permission(reviewer);PERFORM public.treasury_require_permission(prep_reviewer);
 fresh:=public.build_settlement_v11_candidate(d.id);
 IF encode(sha256(convert_to(fresh::text,'UTF8')),'hex') IS DISTINCT FROM p_candidate_hash OR fresh IS DISTINCT FROM x.candidate
 THEN RAISE EXCEPTION 'stale shortfall preview candidate' USING ERRCODE='40001'; END IF;
 PERFORM public.assert_v11_settlement_approval_source(l.id,d.listing_version_id,p.evidence->'snapshot');
 calc:=fresh->'calculation';
 -- Intentionally narrow reference scope: one original approved partial
 -- shortfall, no unpaid expense, refund, shareholder or exceptional loss.
 IF l.status<>'live' OR l.approved_version_id IS DISTINCT FROM d.listing_version_id
 OR (e.evidence->>'pendingExpenseCount')::integer<>0 OR (e.evidence->>'invalidEvidenceCount')::integer<>0
 OR e.evidence->>'unpaidCostCents' IS DISTINCT FROM '0'
 OR p.evidence#>'{snapshot,listing,shareholder_listing}' IS DISTINCT FROM 'false'::jsonb
 OR coalesce(calc->>'state','') NOT IN ('calculated','zero_distribution_independent_approval_required')
 OR EXISTS(SELECT 1 FROM public.settlements WHERE listing_id=l.id)
 OR (SELECT count(*) FROM public.shipment_sale_shortfalls f JOIN public.shipment_sales a ON a.id=f.sale_id JOIN public.shipments h ON h.id=a.shipment_id
 WHERE h.listing_version_id=d.listing_version_id AND f.status IN ('proposed','approved'))<>1
 OR ss.source#>>'{reconciliation,capitalCents}' IS DISTINCT FROM calc->>'capital'
 OR ss.source#>>'{reconciliation,actualEscrowCents}' IS DISTINCT FROM calc->>'escrow'
 OR ss.source#>>'{reconciliation,receivedCents}' IS DISTINCT FROM d.evidence->>'receiptCents'
 THEN RAISE EXCEPTION 'unsupported shortfall reference scope' USING ERRCODE='23514'; END IF;
 PERFORM public.v11_legacy_recovery_receipt_source((a->>'id')::uuid) FROM jsonb_array_elements(p.evidence#>'{snapshot,receipts}') a;
 plan:=public.v11_general_settlement_distribution_plan(calc,l.manager_party_id,(e.evidence->>'escrowAccountId')::uuid);
 body:=jsonb_build_object('diagnosticId',d.id,'listingId',l.id,'listingVersionId',d.listing_version_id,
 'candidateHash',p_candidate_hash,'sourceHash',p_source_hash,'preparationHash',p.evidence_hash,'liabilityHash',e.evidence_hash,
 'financialRuleVersionId',x.financial_rule_version_id,'shortfallId',p_shortfall,'shortfallSource',ss.source,
 'calculation',calc,'referenceDistribution',plan,'blockers',fresh->'blockers'||jsonb_build_array('specialized_shortfall_posting_policy_required'),
 'policyDecisionRequired',true,'financialApproval',false,'postingAuthorized',false,'executionEnabled',false,'sourceFrozen',false,
 'receivableRecognized',false,'settlementStateChanged',false);
 RETURN jsonb_build_object('preview',body,'previewHash',encode(sha256(convert_to(body::text,'UTF8')),'hex'));
END $$;
REVOKE ALL ON FUNCTION public.v11_locked_shortfall_preview(uuid,uuid,text,uuid,text) FROM PUBLIC,shehnat_api_trade;
CREATE FUNCTION public.revalidate_v11_shortfall_financial_decision(p_actor uuid,p_diagnostic uuid,p_candidate_hash text,p_shortfall uuid,p_source_hash text,p_preview_hash text) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE v jsonb; body jsonb; prep public.settlement_preparation_evidence%ROWTYPE;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF NOT public.v11_shortfall_settlement_approval_enabled() THEN RAISE EXCEPTION 'shortfall settlement approval disabled' USING ERRCODE='55000'; END IF;
 IF p_preview_hash IS NULL OR p_preview_hash !~ '^[0-9a-f]{64}$' THEN RAISE EXCEPTION 'invalid shortfall preview digest' USING ERRCODE='22023'; END IF;
 v:=public.v11_locked_shortfall_preview(p_actor,p_diagnostic,p_candidate_hash,p_shortfall,p_source_hash);
 IF v->>'previewHash' IS DISTINCT FROM p_preview_hash THEN RAISE EXCEPTION 'shortfall financial preview changed' USING ERRCODE='40001'; END IF;
 body:=v->'preview';
 IF EXISTS(SELECT 1 FROM public.settlement_v11_shortfall_sources s WHERE s.shortfall_id=p_shortfall AND s.source_hash=p_source_hash AND s.maker_id=p_actor)
 THEN RAISE EXCEPTION 'independent shortfall financial approver required' USING ERRCODE='42501'; END IF;
 SELECT * INTO STRICT prep FROM public.settlement_preparation_evidence WHERE diagnostic_id=p_diagnostic;
 -- Approve only the exact narrow plan. Retain original preview blockers as
 -- evidence; the approval itself cannot post, freeze or complete anything.
 RETURN (body->'referenceDistribution')||jsonb_build_object(
 'diagnosticId',p_diagnostic,'candidateHash',p_candidate_hash,'listingId',body->>'listingId','listingVersionId',body->>'listingVersionId',
 'sourceHash',prep.source_hash,'preparationHash',body->>'preparationHash','liabilityHash',body->>'liabilityHash',
 'financialRuleVersionId',body->>'financialRuleVersionId','decision','approve_settlement','settlementScope','approved_original_partial_shortfall',
 'shortfallId',p_shortfall,'shortfallSourceHash',p_source_hash,'previewHash',p_preview_hash,
 'referenceBlockers',body->'blockers','financialApproval',true,'sourceFrozen',false,'postingAuthorized',false,
 'executionEnabled',false,'receivableRecognized',false,'listingClosureAuthorized',false);
END $$;
REVOKE ALL ON FUNCTION public.revalidate_v11_shortfall_financial_decision(uuid,uuid,text,uuid,text,text) FROM PUBLIC,shehnat_api_trade;

CREATE FUNCTION public.execute_v11_shortfall_settlement(p_actor uuid,p_diagnostic uuid,p_candidate_hash text,p_plan_hash text) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp SET lock_timeout='1s' AS $$
DECLARE dec public.settlement_v11_financial_decisions%ROWTYPE; cand public.settlement_v11_allocation_candidates%ROWTYPE;
 li public.settlement_expense_liability_evidence%ROWTYPE; diag public.settlement_diagnostic_revisions%ROWTYPE;
 saved public.settlement_v11_execution_receipts%ROWTYPE; plan jsonb; calc jsonb; snap jsonb;
 sid uuid; vid uuid; jid uuid; escrow uuid; row_data jsonb; aid uuid; stage_id uuid;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION 'settlement execution requires READ COMMITTED' USING ERRCODE='25001'; END IF;
 IF p_diagnostic IS NULL OR p_candidate_hash IS NULL OR p_candidate_hash !~ '^[0-9a-f]{64}$' OR p_plan_hash IS NULL OR p_plan_hash !~ '^[0-9a-f]{64}$'
 THEN RAISE EXCEPTION 'invalid settlement execution identity' USING ERRCODE='22023'; END IF;
 SELECT * INTO saved FROM public.settlement_v11_execution_receipts WHERE diagnostic_id=p_diagnostic;
 IF FOUND THEN
  IF NOT public.v11_specialized_decision(saved.diagnostic_id) THEN RAISE EXCEPTION 'specialized settlement decision required' USING ERRCODE='23514'; END IF;
  IF saved.executed_by<>p_actor OR saved.candidate_hash<>p_candidate_hash OR saved.plan_hash<>p_plan_hash
  THEN RAISE EXCEPTION 'settlement execution replay conflict' USING ERRCODE='40001'; END IF;
 ELSE
  IF NOT public.v11_shortfall_settlement_execution_enabled() OR NOT public.v11_shortfall_settlement_approval_enabled() OR NOT public.internal_funding_enabled()
  THEN RAISE EXCEPTION 'settlement execution disabled' USING ERRCODE='55000'; END IF;
  PERFORM public.lock_v11_general_settlement_sources_for(p_diagnostic);
  -- Recheck under exclusion, including role and gate changes.
  PERFORM public.treasury_require_permission(p_actor);
  IF NOT public.v11_shortfall_settlement_execution_enabled() OR NOT public.v11_shortfall_settlement_approval_enabled() OR NOT public.internal_funding_enabled()
  THEN RAISE EXCEPTION 'settlement execution disabled' USING ERRCODE='55000'; END IF;
  SELECT * INTO STRICT dec FROM public.settlement_v11_financial_decisions WHERE diagnostic_id=p_diagnostic;
  SELECT * INTO STRICT cand FROM public.settlement_v11_allocation_candidates WHERE diagnostic_id=p_diagnostic;
  SELECT * INTO STRICT li FROM public.settlement_expense_liability_evidence WHERE diagnostic_id=p_diagnostic;
  SELECT * INTO STRICT diag FROM public.settlement_diagnostic_revisions WHERE id=p_diagnostic;
  IF dec.plan->>'settlementScope' IS DISTINCT FROM 'approved_original_partial_shortfall' THEN RAISE EXCEPTION 'specialized settlement decision required' USING ERRCODE='23514'; END IF;
  IF dec.decision<>'approve_settlement' OR dec.candidate_hash IS DISTINCT FROM p_candidate_hash OR dec.plan_hash IS DISTINCT FROM p_plan_hash
  THEN RAISE EXCEPTION 'exact independent settlement approval required' USING ERRCODE='40001'; END IF;
  IF cand.maker_id=p_actor OR cand.maker_id=dec.decided_by THEN RAISE EXCEPTION 'independent settlement executor required' USING ERRCODE='42501'; END IF;
  PERFORM 1 FROM public.listings WHERE id=dec.listing_id FOR UPDATE NOWAIT;
  IF NOT pg_try_advisory_xact_lock(hashtextextended('settlement-v11:'||p_diagnostic::text,0)) THEN RAISE EXCEPTION 'settlement journal key busy' USING ERRCODE='55P03'; END IF;
  escrow:=(li.evidence->>'escrowAccountId')::uuid;
  PERFORM la.id FROM public.ledger_accounts la WHERE la.id=escrow OR EXISTS(SELECT 1 FROM jsonb_array_elements(dec.plan->'journalLines') x WHERE la.id=(x->>'account_id')::uuid)
  ORDER BY la.id FOR UPDATE OF la NOWAIT;
  plan:=public.revalidate_v11_shortfall_financial_decision(dec.decided_by,p_diagnostic,p_candidate_hash,
   (dec.plan->>'shortfallId')::uuid,dec.plan->>'shortfallSourceHash',dec.plan->>'previewHash');
  IF plan IS DISTINCT FROM dec.plan OR encode(sha256(convert_to(plan::text,'UTF8')),'hex') IS DISTINCT FROM p_plan_hash
  THEN RAISE EXCEPTION 'stale settlement execution plan' USING ERRCODE='40001'; END IF;
  IF public.listing_retention_remaining(escrow)<>0 THEN RAISE EXCEPTION 'retention requires specialized settlement' USING ERRCODE='23514'; END IF;
  calc:=cand.candidate->'calculation';
  snap:=jsonb_build_object('diagnosticId',dec.diagnostic_id,'candidateHash',dec.candidate_hash,'planHash',dec.plan_hash,
   'sourceHash',dec.source_hash,'preparationHash',cand.preparation_hash,'liabilityHash',cand.liability_hash,'calculation',calc);
  INSERT INTO public.settlements(listing_id,listing_version_id,created_by) VALUES(dec.listing_id,dec.listing_version_id,cand.maker_id) RETURNING id INTO sid;
  INSERT INTO public.settlement_versions(settlement_id,listing_id,revision,financial_rule_version_id,calculation_version,
   capital_cents,paid_cost_cents,received_sale_cents,gross_cents,fee_cents,net_cents,manager_share_cents,pool_cents,escrow_balance_cents,
   treasury_profit_cents,shareholder_share_cents,reserve_share_cents,input_snapshot,input_hash,proposed_by)
  VALUES(sid,dec.listing_id,1,cand.financial_rule_version_id,'SHEHNAT-FBR-001-v1.1',
   (calc->>'capital')::bigint,(li.evidence->>'paidCostCents')::bigint,(diag.evidence->>'receiptCents')::bigint,
   (calc->>'gross')::bigint,(calc->>'fee')::bigint,(calc->>'net')::bigint,(calc->>'manager')::bigint,(calc->>'pool')::bigint,
   (calc->>'escrow')::bigint,(calc->>'treasuryProfit')::bigint,0,0,snap,encode(sha256(convert_to(snap::text,'UTF8')),'hex'),cand.maker_id)
  RETURNING id INTO vid;
  FOR row_data IN SELECT value FROM jsonb_array_elements(calc->'allocations') LOOP
   INSERT INTO public.settlement_allocations(settlement_version_id,listing_id,contribution_id,capital_cents,profit_loss_cents,payout_cents)
   VALUES(vid,dec.listing_id,(row_data->>'id')::uuid,(row_data->>'capital')::bigint,(row_data->>'result')::bigint,(row_data->>'payout')::bigint);
  END LOOP;
  FOR row_data IN SELECT value FROM jsonb_array_elements(plan->'distributions') LOOP
   aid:=NULL;
   IF row_data->>'contributionId' IS NOT NULL THEN SELECT id INTO STRICT aid FROM public.settlement_allocations WHERE settlement_version_id=vid AND contribution_id=(row_data->>'contributionId')::uuid; END IF;
   INSERT INTO public.settlement_distributions(settlement_version_id,allocation_id,distribution_kind,beneficiary_party_id,destination_account_id,amount_cents)
   VALUES(vid,aid,row_data->>'kind',(row_data->>'partyId')::uuid,(row_data->>'accountId')::uuid,(row_data->>'amountCents')::bigint);
  END LOOP;
  IF (plan->>'monetaryJournalRequired')::boolean THEN
   jid:=public.ledger_post('settlement_v11_distribution','settlement-v11:'||p_diagnostic::text,plan->'journalLines',sid::text,NULL,p_actor);
  ELSIF plan->'journalLines' IS DISTINCT FROM '[]'::jsonb THEN RAISE EXCEPTION 'zero distribution cannot post'; END IF;
  IF (SELECT balance_cents FROM public.ledger_balances WHERE account_id=escrow) IS DISTINCT FROM 0::numeric
  THEN RAISE EXCEPTION 'settlement escrow did not close exactly' USING ERRCODE='23514'; END IF;
  INSERT INTO public.settlement_v11_execution_receipts(diagnostic_id,listing_id,settlement_id,settlement_version_id,candidate_hash,plan_hash,executed_by,journal_id,zero_distribution)
  VALUES(p_diagnostic,dec.listing_id,sid,vid,p_candidate_hash,p_plan_hash,p_actor,jid,(plan->>'zeroDistribution')::boolean) RETURNING * INTO saved;
  UPDATE public.settlements SET status='posted',current_revision=1,approved_version_id=vid,ledger_transaction_id=jid,posted_at=saved.executed_at,version=version+1 WHERE id=sid;
  -- Investor distribution is posted. Final listing closure is not authorized;
  -- preserve live listing identity, stage 5 and the original approved shortfall.
  INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
  VALUES(p_actor,'user','settlement.v11.shortfall_execute','settlement',sid,jsonb_build_object('diagnosticId',p_diagnostic,'candidateHash',p_candidate_hash,'planHash',p_plan_hash,'journalId',jid,'zeroDistribution',saved.zero_distribution));
  INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,payload)
  VALUES('settlement.shortfall_posted','settlement',sid,'settlement-v11:'||p_diagnostic::text,
   jsonb_build_object('settlementId',sid,'settlementVersionId',vid,'listingId',dec.listing_id,'journalId',jid,'zeroDistribution',saved.zero_distribution,'listingClosureAuthorized',false,'shortfallId',dec.plan->>'shortfallId'));
 END IF;
 RETURN jsonb_build_object('diagnosticId',saved.diagnostic_id,'candidateHash',saved.candidate_hash,'planHash',saved.plan_hash,
 'settlementId',saved.settlement_id,'settlementVersionId',saved.settlement_version_id,'journalId',saved.journal_id,
 'zeroDistribution',saved.zero_distribution,'executedAt',saved.executed_at,'status','posted','listingStatus','live','stage',5,'listingClosureAuthorized',false);
END $$;
REVOKE ALL ON FUNCTION public.execute_v11_shortfall_settlement(uuid,uuid,text,text) FROM PUBLIC,shehnat_api_trade;

-- LRC-06..10: common writer/maintenance barrier before listing/bank/account
-- locks. The existing global settlement fallback remains unchanged.
CREATE FUNCTION public.lock_v11_recovery_receipt_sources(p_settlement uuid) RETURNS void
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp SET lock_timeout='1s' AS $$
DECLARE lid uuid;
BEGIN
 SELECT listing_id INTO STRICT lid FROM public.settlements WHERE id=p_settlement;
 PERFORM public.lock_v11_listing_settlement_sources(lid);
 PERFORM 1 FROM public.listings WHERE id=lid FOR UPDATE NOWAIT;
 IF NOT FOUND OR NOT EXISTS(SELECT 1 FROM public.settlements WHERE id=p_settlement AND listing_id=lid) THEN
  RAISE EXCEPTION 'recovery settlement listing changed' USING ERRCODE='40001';
 END IF;
END $$;
REVOKE ALL ON FUNCTION public.lock_v11_recovery_receipt_sources(uuid) FROM PUBLIC,shehnat_api_trade;

-- Bank row first; confirmation also holds the journal key. Include every
-- original journal account as well as incoming escrow and external clearing.
CREATE FUNCTION public.lock_v11_recovery_receipt_accounts(p_settlement uuid) RETURNS void
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp SET lock_timeout='1s' AS $$
BEGIN
 PERFORM a.id FROM public.ledger_accounts a WHERE
  (a.kind='escrow' AND a.listing_id=(SELECT listing_id FROM public.settlements WHERE id=p_settlement))
  OR (a.kind='external' AND a.code='external:clearing')
  OR EXISTS(SELECT 1 FROM public.ledger_entries e JOIN public.settlements s ON s.ledger_transaction_id=e.transaction_id WHERE s.id=p_settlement AND e.account_id=a.id)
 ORDER BY a.id FOR UPDATE OF a NOWAIT;
END $$;
REVOKE ALL ON FUNCTION public.lock_v11_recovery_receipt_accounts(uuid) FROM PUBLIC,shehnat_api_trade;

-- Group 01: validate the original *posted* typed decision and the exact
-- approved shortfall snapshot. Do not rebuild a pre-posting escrow snapshot
-- after distribution; it has legitimately changed. Reverify stable evidence.
CREATE FUNCTION public.assert_v11_recovery_original_source(p_settlement uuid,p_shortfall uuid) RETURNS void
LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE st public.settlements%ROWTYPE; x public.settlement_v11_execution_receipts%ROWTYPE;
 d public.settlement_v11_financial_decisions%ROWTYPE; ss public.settlement_v11_shortfall_sources%ROWTYPE;
 f public.shipment_sale_shortfalls%ROWTYPE; sale public.shipment_sales%ROWTYPE;
 sh public.shipments%ROWTYPE; doc_hash text; originals jsonb;
BEGIN
 SELECT * INTO STRICT st FROM public.settlements WHERE id=p_settlement;
 SELECT * INTO x FROM public.settlement_v11_execution_receipts WHERE settlement_id=st.id;
 IF NOT FOUND OR st.status<>'posted' OR st.approved_version_id IS DISTINCT FROM x.settlement_version_id
 OR st.ledger_transaction_id IS DISTINCT FROM x.journal_id OR st.posted_at IS DISTINCT FROM x.executed_at
 OR x.zero_distribution OR x.journal_id IS NULL
 THEN RAISE EXCEPTION 'exact posted shortfall execution required' USING ERRCODE='23514'; END IF;
 SELECT * INTO STRICT d FROM public.settlement_v11_financial_decisions WHERE diagnostic_id=x.diagnostic_id;
 IF d.plan->>'settlementScope' IS DISTINCT FROM 'approved_original_partial_shortfall'
 OR d.plan->>'shortfallId' IS DISTINCT FROM p_shortfall::text
 OR d.plan->'listingClosureAuthorized' IS DISTINCT FROM 'false'::jsonb
 THEN RAISE EXCEPTION 'original shortfall decision mismatch' USING ERRCODE='23514'; END IF;
 PERFORM public.assert_v11_execution_records(x);
 SELECT * INTO ss FROM public.settlement_v11_shortfall_sources
 WHERE shortfall_id=p_shortfall AND source_hash=d.plan->>'shortfallSourceHash';
 IF NOT FOUND OR ss.listing_id IS DISTINCT FROM st.listing_id OR ss.listing_version_id IS DISTINCT FROM st.listing_version_id
 OR NOT EXISTS(SELECT 1 FROM public.settlement_v11_shortfall_source_reviews r
 WHERE r.shortfall_id=ss.shortfall_id AND r.source_hash=ss.source_hash
 AND r.disposition='evidence_examined' AND r.reviewer_id<>ss.maker_id)
 THEN RAISE EXCEPTION 'exact reviewed original shortfall source required' USING ERRCODE='23514'; END IF;
 SELECT * INTO STRICT f FROM public.shipment_sale_shortfalls WHERE id=p_shortfall;
 SELECT * INTO STRICT sale FROM public.shipment_sales WHERE id=f.sale_id;
 SELECT * INTO STRICT sh FROM public.shipments WHERE id=sale.shipment_id;
 IF f.status<>'approved' OR f.decided_by IS NULL OR f.decided_by=f.requested_by
 OR sale.status<>'confirmed' OR sale.sale_kind<>'original' OR f.sale_version<>sale.version
 OR sh.listing_version_id IS DISTINCT FROM st.listing_version_id
 OR f.receipt_snapshot_cents+f.amount_cents<>sale.amount_cents
 OR ss.source->>'saleId' IS DISTINCT FROM sale.id::text OR ss.source->>'shipmentId' IS DISTINCT FROM sh.id::text
 OR ss.source->>'saleVersion' IS DISTINCT FROM sale.version::text
 OR ss.source->>'invoiceCents' IS DISTINCT FROM sale.amount_cents::text
 OR ss.source->>'receivedCents' IS DISTINCT FROM f.receipt_snapshot_cents::text
 OR ss.source->>'shortfallCents' IS DISTINCT FROM f.amount_cents::text
 OR ss.source->>'requestedBy' IS DISTINCT FROM f.requested_by::text
 OR ss.source->>'decidedBy' IS DISTINCT FROM f.decided_by::text
 OR (ss.source->>'decidedAt')::timestamptz IS DISTINCT FROM f.decided_at
 OR ss.source->>'evidenceVersionId' IS DISTINCT FROM f.evidence_version_id::text
 THEN RAISE EXCEPTION 'original shortfall snapshot changed' USING ERRCODE='40001'; END IF;
 SELECT dv.sha256::text INTO doc_hash FROM public.shipment_sale_evidence e
 JOIN public.document_versions dv ON dv.id=e.document_version_id JOIN public.documents doc ON doc.id=dv.document_id
 WHERE e.shipment_id=sh.id AND e.purpose='sale_shortfall' AND dv.id=f.evidence_version_id
 AND dv.scan_status='clean' AND doc.status='active' AND doc.document_type='sale_shortfall';
 IF doc_hash IS NULL OR doc_hash IS DISTINCT FROM ss.source->>'evidenceSha256'
 THEN RAISE EXCEPTION 'original shortfall evidence changed' USING ERRCODE='40001'; END IF;
 SELECT coalesce(jsonb_agg(public.v11_legacy_recovery_receipt_source(r.id) ORDER BY r.id),'[]'::jsonb)
 INTO originals FROM (SELECT id FROM public.shipment_sale_receipts WHERE sale_id=sale.id ORDER BY id LIMIT 5001) r;
 IF jsonb_array_length(originals) NOT BETWEEN 1 AND 5000 OR originals IS DISTINCT FROM ss.source->'receipts'
 THEN RAISE EXCEPTION 'original shortfall receipts changed' USING ERRCODE='40001'; END IF;
END $$;
REVOKE ALL ON FUNCTION public.assert_v11_recovery_original_source(uuid,uuid) FROM PUBLIC,shehnat_api_trade;

-- FBR-001 v1.1 item 8: a platform-only, independently owner-authorized
-- Reserve-to-Treasury transfer. No listing, shareholder activation, new
-- source of Reserve cash, or discretionary destination is introduced.
-- This is operator-only development scope; execution defaults disabled.
INSERT INTO public.system_settings(key,value,value_type,category,is_editable)
 VALUES('finance.v11_reserve_transfer_enabled','false','boolean','finance',false);

CREATE TABLE public.settlement_v11_reserve_transfer_requests(
 id uuid PRIMARY KEY,
 maker_id uuid NOT NULL REFERENCES public.users(id),
 source_account_id uuid NOT NULL REFERENCES public.ledger_accounts(id),
 destination_account_id uuid NOT NULL REFERENCES public.ledger_accounts(id),
 amount_cents bigint NOT NULL CHECK(amount_cents>0),
 reason text NOT NULL CHECK(length(reason) BETWEEN 1 AND 1000 AND reason=btrim(reason)),
 plan_hash text NOT NULL CHECK(plan_hash ~ '^[0-9a-f]{64}$'),
 created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 CHECK(source_account_id<>destination_account_id),
 UNIQUE(id,plan_hash)
);
CREATE TABLE public.settlement_v11_reserve_transfer_executions(
 request_id uuid PRIMARY KEY,
 plan_hash text NOT NULL,
 approved_by uuid NOT NULL REFERENCES public.users(id),
 approval_reason text NOT NULL CHECK(length(approval_reason) BETWEEN 1 AND 1000 AND approval_reason=btrim(approval_reason)),
 journal_id uuid NOT NULL UNIQUE REFERENCES public.ledger_transactions(id),
 executed_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 FOREIGN KEY(request_id,plan_hash) REFERENCES public.settlement_v11_reserve_transfer_requests(id,plan_hash)
);
ALTER TABLE public.settlement_v11_reserve_transfer_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.settlement_v11_reserve_transfer_executions ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.settlement_v11_reserve_transfer_requests,public.settlement_v11_reserve_transfer_executions
 FROM PUBLIC,shehnat_api_trade,shehnat_api_staff_review,shehnat_api_onboarding;

CREATE FUNCTION public.v11_reserve_transfer_enabled() RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $reserve$
 SELECT coalesce((SELECT value='true'::jsonb FROM public.system_settings
 WHERE key='finance.v11_reserve_transfer_enabled'),false) AND public.internal_funding_enabled()
$reserve$;
CREATE FUNCTION public.v11_reserve_transfer_hash(p_request uuid,p_maker uuid,p_source uuid,p_destination uuid,p_amount bigint,p_reason text)
RETURNS text LANGUAGE sql IMMUTABLE SET search_path=pg_catalog,public,pg_temp AS $reserve$
 SELECT encode(sha256(convert_to(jsonb_build_object('policy','SHEHNAT-FBR-001-v1.1','requestId',p_request,
 'makerId',p_maker,'sourceAccountId',p_source,'destinationAccountId',p_destination,
 'amountCents',p_amount::text,'reason',p_reason)::text,'UTF8')),'hex')
$reserve$;

-- Platform-wide account movement has no listing writer key. Reuse common
-- maintenance exclusion, ordered metadata protection and the ledger journal
-- key/account order. ROW EXCLUSIVE relation locks conflict with the retained
-- global fallback without introducing a new listing writer mapping.
CREATE FUNCTION public.lock_v11_reserve_transfer(p_request uuid) RETURNS void
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp SET lock_timeout='1s' AS $reserve$
DECLARE tab text; n integer;
BEGIN
 IF current_setting('transaction_isolation')<>'read committed' OR p_request IS NULL
 THEN RAISE EXCEPTION 'Reserve transfer requires READ COMMITTED and request identity' USING ERRCODE='25001'; END IF;
 IF NOT pg_try_advisory_xact_lock_shared(hashtextextended('shehnat:v11:writer-truncate',169))
 THEN RAISE EXCEPTION 'Reserve transfer maintenance busy' USING ERRCODE='55P03'; END IF;
 FOR tab IN SELECT unnest(ARRAY['ledger_accounts','ledger_entries','ledger_transactions','permissions',
 'role_permissions','roles','system_settings','user_roles','users']::text[]) ORDER BY 1 LOOP
  EXECUTE format('LOCK TABLE public.%I IN %s MODE NOWAIT',tab,
   CASE WHEN tab IN ('ledger_entries','ledger_transactions') THEN 'ROW EXCLUSIVE' ELSE 'SHARE' END);
 END LOOP;
 IF NOT pg_try_advisory_xact_lock(hashtextextended('reserve-transfer-v11:'||p_request::text,0))
 THEN RAISE EXCEPTION 'Reserve transfer journal key busy' USING ERRCODE='55P03'; END IF;
 PERFORM a.id FROM public.ledger_accounts a
 WHERE (a.code='platform:reserve' AND a.kind='reserve') OR (a.code='platform:treasury' AND a.kind='treasury')
 ORDER BY a.id FOR UPDATE OF a NOWAIT;
 GET DIAGNOSTICS n=ROW_COUNT;
 IF n<>2 THEN RAISE EXCEPTION 'Reserve and Treasury account identities required' USING ERRCODE='23514'; END IF;
END $reserve$;

CREATE FUNCTION public.guard_v11_reserve_transfer_request() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp SET lock_timeout='1s' AS $reserve$
BEGIN
 PERFORM public.lock_v11_reserve_transfer(NEW.id);
 PERFORM public.treasury_require_permission(NEW.maker_id);
 IF NOT EXISTS(SELECT 1 FROM public.ledger_accounts WHERE id=NEW.source_account_id AND code='platform:reserve' AND kind='reserve')
 OR NOT EXISTS(SELECT 1 FROM public.ledger_accounts WHERE id=NEW.destination_account_id AND code='platform:treasury' AND kind='treasury')
 OR NEW.plan_hash IS DISTINCT FROM public.v11_reserve_transfer_hash(NEW.id,NEW.maker_id,NEW.source_account_id,NEW.destination_account_id,NEW.amount_cents,NEW.reason)
 THEN RAISE EXCEPTION 'Reserve transfer source or plan mismatch' USING ERRCODE='23514'; END IF;
 IF NEW.amount_cents>coalesce((SELECT balance_cents FROM public.ledger_balances WHERE account_id=NEW.source_account_id),0)
 THEN RAISE EXCEPTION 'insufficient Reserve balance' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $reserve$;
CREATE TRIGGER guard_v11_reserve_transfer_request BEFORE INSERT ON public.settlement_v11_reserve_transfer_requests
 FOR EACH ROW EXECUTE FUNCTION public.guard_v11_reserve_transfer_request();
CREATE TRIGGER immutable_v11_reserve_transfer_request BEFORE UPDATE OR DELETE ON public.settlement_v11_reserve_transfer_requests
 FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_v11_reserve_transfer_request_truncate BEFORE TRUNCATE ON public.settlement_v11_reserve_transfer_requests
 FOR EACH STATEMENT EXECUTE FUNCTION public.common_reject_mutation();

CREATE FUNCTION public.propose_v11_reserve_transfer(p_actor uuid,p_request uuid,p_amount bigint,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp SET lock_timeout='1s' AS $reserve$
DECLARE req public.settlement_v11_reserve_transfer_requests%ROWTYPE; src uuid; dest uuid; digest text;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_request IS NULL OR p_amount IS NULL OR p_amount<=0 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000
 THEN RAISE EXCEPTION 'invalid Reserve transfer proposal' USING ERRCODE='22023'; END IF;
 PERFORM public.lock_v11_reserve_transfer(p_request);
 PERFORM public.treasury_require_permission(p_actor);
 SELECT id INTO STRICT src FROM public.ledger_accounts WHERE code='platform:reserve' AND kind='reserve';
 SELECT id INTO STRICT dest FROM public.ledger_accounts WHERE code='platform:treasury' AND kind='treasury';
 digest:=public.v11_reserve_transfer_hash(p_request,p_actor,src,dest,p_amount,btrim(p_reason));
 SELECT * INTO req FROM public.settlement_v11_reserve_transfer_requests WHERE id=p_request;
 IF FOUND THEN
  IF req.plan_hash IS DISTINCT FROM digest THEN RAISE EXCEPTION 'Reserve transfer proposal conflict' USING ERRCODE='40001'; END IF;
 ELSE
  INSERT INTO public.settlement_v11_reserve_transfer_requests(id,maker_id,source_account_id,destination_account_id,amount_cents,reason,plan_hash)
  VALUES(p_request,p_actor,src,dest,p_amount,btrim(p_reason),digest) RETURNING * INTO req;
  INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
  VALUES(p_actor,'user','reserve_transfer.propose','reserve_transfer',req.id,
   jsonb_build_object('planHash',req.plan_hash,'amountCents',req.amount_cents::text,'sourceAccountId',src,'destinationAccountId',dest,'reason',req.reason));
 END IF;
 RETURN jsonb_build_object('requestId',req.id,'planHash',req.plan_hash,'amountCents',req.amount_cents::text,
 'sourceAccountId',req.source_account_id,'destinationAccountId',req.destination_account_id,'createdAt',req.created_at,'postingAuthorized',false);
END $reserve$;

CREATE FUNCTION public.assert_v11_reserve_transfer_execution(p_execution public.settlement_v11_reserve_transfer_executions)
RETURNS void LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp AS $reserve$
DECLARE req public.settlement_v11_reserve_transfer_requests%ROWTYPE; jr public.ledger_transactions%ROWTYPE; actual jsonb; expected jsonb;
BEGIN
 SELECT * INTO STRICT req FROM public.settlement_v11_reserve_transfer_requests WHERE id=p_execution.request_id;
 SELECT * INTO STRICT jr FROM public.ledger_transactions WHERE id=p_execution.journal_id;
 SELECT jsonb_agg(jsonb_build_object('account_id',e.account_id,'amount_cents',e.amount_cents::text) ORDER BY e.account_id)
 INTO actual FROM public.ledger_entries e WHERE e.transaction_id=jr.id;
 SELECT jsonb_agg(jsonb_build_object('account_id',v.account_id,'amount_cents',v.amount_cents::text) ORDER BY v.account_id)
 INTO expected FROM (VALUES(req.source_account_id,-req.amount_cents),(req.destination_account_id,req.amount_cents)) v(account_id,amount_cents);
 IF p_execution.approved_by=req.maker_id OR p_execution.plan_hash IS DISTINCT FROM req.plan_hash
 OR jr.status<>'posted' OR jr.kind<>'reserve_transfer_v11' OR jr.created_by IS DISTINCT FROM p_execution.approved_by
 OR jr.reference IS DISTINCT FROM req.id::text OR jr.idempotency_key IS DISTINCT FROM 'reserve-transfer-v11:'||req.id::text
 OR jr.memo IS DISTINCT FROM p_execution.approval_reason OR jr.reverses_transaction_id IS NOT NULL
 OR actual IS DISTINCT FROM expected
 OR EXISTS(SELECT 1 FROM public.ledger_transactions j WHERE j.reverses_transaction_id=jr.id AND j.status='posted')
 THEN RAISE EXCEPTION 'Reserve transfer execution journal mismatch' USING ERRCODE='23514'; END IF;
END $reserve$;

CREATE FUNCTION public.guard_v11_reserve_transfer_execution() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp SET lock_timeout='1s' AS $reserve$
DECLARE req public.settlement_v11_reserve_transfer_requests%ROWTYPE;
BEGIN
 PERFORM public.lock_v11_reserve_transfer(NEW.request_id);
 IF NOT public.v11_reserve_transfer_enabled() THEN RAISE EXCEPTION 'Reserve transfer disabled' USING ERRCODE='55000'; END IF;
 SELECT * INTO STRICT req FROM public.settlement_v11_reserve_transfer_requests WHERE id=NEW.request_id;
 PERFORM public.treasury_require_permission(req.maker_id);
 PERFORM public.treasury_require_permission(NEW.approved_by);
 IF NOT public.common_is_owner(NEW.approved_by) OR NEW.approved_by=req.maker_id
 THEN RAISE EXCEPTION 'independent Reserve owner approval required' USING ERRCODE='42501'; END IF;
 PERFORM public.assert_v11_reserve_transfer_execution(NEW);
 RETURN NEW;
END $reserve$;
CREATE TRIGGER guard_v11_reserve_transfer_execution BEFORE INSERT ON public.settlement_v11_reserve_transfer_executions
 FOR EACH ROW EXECUTE FUNCTION public.guard_v11_reserve_transfer_execution();
CREATE TRIGGER immutable_v11_reserve_transfer_execution BEFORE UPDATE OR DELETE ON public.settlement_v11_reserve_transfer_executions
 FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_v11_reserve_transfer_execution_truncate BEFORE TRUNCATE ON public.settlement_v11_reserve_transfer_executions
 FOR EACH STATEMENT EXECUTE FUNCTION public.common_reject_mutation();

-- Owner approval and execution are one atomic operation. No extra executor
-- role, automatic transfer, or standing approval is inferred from item 8.
CREATE FUNCTION public.approve_execute_v11_reserve_transfer(p_actor uuid,p_request uuid,p_hash text,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp SET lock_timeout='1s' AS $reserve$
DECLARE req public.settlement_v11_reserve_transfer_requests%ROWTYPE; ex public.settlement_v11_reserve_transfer_executions%ROWTYPE; lines jsonb; journal uuid;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_request IS NULL OR p_hash IS NULL OR p_hash !~ '^[0-9a-f]{64}$' OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000
 THEN RAISE EXCEPTION 'invalid Reserve transfer approval' USING ERRCODE='22023'; END IF;
 IF NOT public.v11_reserve_transfer_enabled() THEN RAISE EXCEPTION 'Reserve transfer disabled' USING ERRCODE='55000'; END IF;
 PERFORM public.lock_v11_reserve_transfer(p_request);
 IF NOT public.v11_reserve_transfer_enabled() THEN RAISE EXCEPTION 'Reserve transfer disabled' USING ERRCODE='55000'; END IF;
 SELECT * INTO STRICT req FROM public.settlement_v11_reserve_transfer_requests WHERE id=p_request;
 PERFORM public.treasury_require_permission(req.maker_id);
 PERFORM public.treasury_require_permission(p_actor);
 IF NOT public.common_is_owner(p_actor) OR p_actor=req.maker_id
 THEN RAISE EXCEPTION 'independent Reserve owner approval required' USING ERRCODE='42501'; END IF;
 IF req.plan_hash IS DISTINCT FROM p_hash THEN RAISE EXCEPTION 'Reserve transfer plan mismatch' USING ERRCODE='40001'; END IF;
 SELECT * INTO ex FROM public.settlement_v11_reserve_transfer_executions WHERE request_id=p_request;
 IF FOUND THEN
  IF ex.approved_by IS DISTINCT FROM p_actor OR ex.approval_reason IS DISTINCT FROM btrim(p_reason)
  THEN RAISE EXCEPTION 'Reserve transfer approval conflict' USING ERRCODE='40001'; END IF;
  PERFORM public.assert_v11_reserve_transfer_execution(ex);
 ELSE
  IF req.amount_cents>coalesce((SELECT balance_cents FROM public.ledger_balances WHERE account_id=req.source_account_id),0)
  THEN RAISE EXCEPTION 'insufficient Reserve balance' USING ERRCODE='23514'; END IF;
  SELECT jsonb_agg(jsonb_build_object('account_id',v.account_id,'amount_cents',v.amount_cents::text) ORDER BY v.account_id)
  INTO lines FROM (VALUES(req.source_account_id,-req.amount_cents),(req.destination_account_id,req.amount_cents)) v(account_id,amount_cents);
  journal:=public.ledger_post('reserve_transfer_v11','reserve-transfer-v11:'||req.id::text,lines,req.id::text,btrim(p_reason),p_actor);
  INSERT INTO public.settlement_v11_reserve_transfer_executions(request_id,plan_hash,approved_by,approval_reason,journal_id)
  VALUES(req.id,req.plan_hash,p_actor,btrim(p_reason),journal) RETURNING * INTO ex;
  INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
  VALUES(p_actor,'user','reserve_transfer.approve_execute','reserve_transfer',req.id,
   jsonb_build_object('planHash',req.plan_hash,'makerId',req.maker_id,'amountCents',req.amount_cents::text,'journalId',journal,'reason',ex.approval_reason));
 END IF;
 RETURN jsonb_build_object('requestId',req.id,'planHash',req.plan_hash,'amountCents',req.amount_cents::text,
 'approvedBy',ex.approved_by,'journalId',ex.journal_id,'executedAt',ex.executed_at,'executionRecorded',true);
END $reserve$;

-- Even a journal posted via an internal primitive must have a matching
-- immutable owner-authorized domain receipt before commit. No generic
-- reversal policy is inferred. This read-only deferred check is definer
-- scoped because existing unrelated restricted writers also commit journals.
CREATE FUNCTION public.check_v11_reserve_transfer_journal() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $reserve$
BEGIN
 IF NEW.status='posted' AND NEW.kind='reserve_transfer_v11'
 AND NOT EXISTS(SELECT 1 FROM public.settlement_v11_reserve_transfer_executions WHERE journal_id=NEW.id)
 THEN RAISE EXCEPTION 'Reserve transfer journal requires execution receipt' USING ERRCODE='23514'; END IF;
 IF NEW.status='posted' AND NEW.reverses_transaction_id IS NOT NULL
 AND EXISTS(SELECT 1 FROM public.settlement_v11_reserve_transfer_executions WHERE journal_id=NEW.reverses_transaction_id)
 THEN RAISE EXCEPTION 'Reserve transfer reversal requires approved policy' USING ERRCODE='23514'; END IF;
 RETURN NULL;
END $reserve$;
CREATE CONSTRAINT TRIGGER check_v11_reserve_transfer_journal AFTER INSERT OR UPDATE ON public.ledger_transactions
 DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION public.check_v11_reserve_transfer_journal();
REVOKE ALL ON FUNCTION public.v11_reserve_transfer_enabled(),
 public.v11_reserve_transfer_hash(uuid,uuid,uuid,uuid,bigint,text),
 public.lock_v11_reserve_transfer(uuid),public.guard_v11_reserve_transfer_request(),
 public.propose_v11_reserve_transfer(uuid,uuid,bigint,text),
 public.assert_v11_reserve_transfer_execution(public.settlement_v11_reserve_transfer_executions),
 public.guard_v11_reserve_transfer_execution(),public.approve_execute_v11_reserve_transfer(uuid,uuid,text,text),
 public.check_v11_reserve_transfer_journal()
 FROM PUBLIC,shehnat_api_trade,shehnat_api_staff_review,shehnat_api_onboarding;

COMMIT;
