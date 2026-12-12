BEGIN;
-- Provisional identity. Read-only preparation checks, not permission to create a settlement.
CREATE FUNCTION public.staff_settlement_preparation_check(p_actor uuid,p_listing uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE l public.listings%ROWTYPE; v public.listing_versions%ROWTYPE; r public.financial_rule_versions%ROWTYPE; existing jsonb; blockers text[]:=ARRAY[]::text[]; caps jsonb;
BEGIN
 caps:=public.overrun_staff_capabilities(p_actor);
 IF NOT (coalesce((caps->>'operations')::boolean,false) OR coalesce((caps->>'finance')::boolean,false)) THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF current_setting('transaction_isolation') NOT IN ('repeatable read','serializable') THEN RAISE EXCEPTION 'consistent preparation snapshot required' USING ERRCODE='25001'; END IF;
 SELECT * INTO l FROM public.listings WHERE id=p_listing AND approved_version_id IS NOT NULL FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO STRICT v FROM public.listing_versions WHERE id=l.approved_version_id;
 SELECT * INTO STRICT r FROM public.financial_rule_versions WHERE id=v.financial_rule_version_id;
 existing:=public.sale_listing_reconciliation(p_actor,p_listing);
 IF existing->'preconditionsSatisfied' IS DISTINCT FROM 'true'::jsonb THEN blockers:=array_append(blockers,'collection_or_finance_preconditions_open'); END IF;
 IF NOT EXISTS(SELECT 1 FROM public.shipments WHERE listing_version_id=v.id) THEN blockers:=array_append(blockers,'no_shipments'); END IF;
 IF r.status<>'approved' OR r.effective_from IS NULL OR r.effective_from>transaction_timestamp() OR (r.effective_to IS NOT NULL AND r.effective_to<=transaction_timestamp()) THEN blockers:=array_append(blockers,'effective_rule_required'); END IF;
 IF EXISTS(SELECT 1 FROM public.listing_parties WHERE listing_version_id=v.id AND is_shareholder) OR EXISTS(SELECT 1 FROM public.listing_shareholder_approvals WHERE listing_version_id=v.id) THEN blockers:=array_append(blockers,'shareholder_policy_required'); END IF;
 IF EXISTS(SELECT 1 FROM public.contribution_refunds WHERE listing_id=l.id) THEN blockers:=array_append(blockers,'refund_policy_required'); END IF;
 IF NOT EXISTS(SELECT 1 FROM public.contributions WHERE listing_id=l.id) OR EXISTS(SELECT 1 FROM public.contributions WHERE listing_id=l.id AND listing_version_id<>v.id) THEN blockers:=array_append(blockers,'contribution_version_review_required'); END IF;
 IF EXISTS(SELECT 1 FROM public.funding_requests WHERE listing_id=l.id AND status IN ('proposed','approved')) OR EXISTS(SELECT 1 FROM public.expense_overrun_requests WHERE listing_id=l.id AND status IN ('proposed','approved')) OR EXISTS(SELECT 1 FROM public.sale_proceeds_utilizations u JOIN public.shipment_expenses e ON e.id=u.target_expense_id JOIN public.shipments s ON s.id=e.shipment_id WHERE s.listing_version_id=v.id AND u.status IN ('proposed','approved')) THEN blockers:=array_append(blockers,'outstanding_financial_obligations'); END IF;
 IF EXISTS(SELECT 1 FROM public.shipment_sale_shortfalls q JOIN public.shipment_sales z ON z.id=q.sale_id JOIN public.shipments s ON s.id=z.shipment_id WHERE s.listing_version_id=v.id AND q.status IN ('proposed','approved')) THEN blockers:=array_append(blockers,'shortfall_policy_required'); END IF;
 IF EXISTS(SELECT 1 FROM public.shipment_resolutions q JOIN public.shipments s ON s.id=q.shipment_id WHERE s.listing_version_id=v.id AND q.status IN ('proposed','approved')) THEN blockers:=array_append(blockers,'pending_shipment_resolution'); END IF;
 -- These remain unconditional release dependencies. Creating an actual settlement would close collection.
 blockers:=blockers||ARRAY['settlement_collection_lifecycle_coordination_required','amendment_overlay_validation_required','approved_distribution_policy_required','trusted_source_journal_attestation_required'];
 RETURN jsonb_build_object('listingId',l.id,'listingVersionId',v.id,'listingVersion',l.version,'ruleVersionId',r.id,'sourceReconciliationBlockers',existing->'blockers','blockers',to_jsonb(blockers),'draftPersistenceEnabled',false,'executionEnabled',false,'eligibleForApproval',false);
END $$;
REVOKE ALL ON FUNCTION public.staff_settlement_preparation_check(uuid,uuid) FROM PUBLIC;
-- Deliberately no runtime grant until canonical contract and lifecycle coordination.
COMMIT;
