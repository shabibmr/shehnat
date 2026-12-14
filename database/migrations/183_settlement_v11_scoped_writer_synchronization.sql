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
COMMIT;
