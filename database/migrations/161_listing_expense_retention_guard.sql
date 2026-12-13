BEGIN;
-- Candidate 156: actual protected cash floor, not a settlement posting adapter.
-- No existing rule is repinned and no gate is activated.
INSERT INTO public.system_settings(key,value,value_type,category,is_editable)
 VALUES('finance.v11_retention_creation_enabled','false','boolean','finance',false);
CREATE TABLE public.listing_expense_retention_commitments(
 listing_id uuid PRIMARY KEY REFERENCES public.listings(id),
 listing_version_id uuid NOT NULL,
 escrow_account_id uuid NOT NULL UNIQUE REFERENCES public.ledger_accounts(id),
 diagnostic_id uuid NOT NULL UNIQUE,
 candidate_hash text NOT NULL,
 authorized_by uuid NOT NULL REFERENCES public.users(id),
 reason text NOT NULL CHECK(length(btrim(reason)) BETWEEN 1 AND 1000),
 initial_cents bigint NOT NULL CHECK(initial_cents>0),
 created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 FOREIGN KEY(listing_version_id,listing_id) REFERENCES public.listing_versions(id,listing_id),
 FOREIGN KEY(diagnostic_id,candidate_hash) REFERENCES public.settlement_v11_allocation_candidates(diagnostic_id,candidate_hash)
);
ALTER TABLE public.listing_expense_retention_commitments ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.listing_expense_retention_commitments FROM PUBLIC,shehnat_api_trade;
CREATE TRIGGER immutable_retention_commitment BEFORE UPDATE OR DELETE ON public.listing_expense_retention_commitments
 FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_retention_commitment_truncate BEFORE TRUNCATE ON public.listing_expense_retention_commitments
 FOR EACH STATEMENT EXECUTE FUNCTION public.common_reject_mutation();

-- Existing approved expense records are the liabilities. Only an exact, closed,
-- non-reversed payment of the original expense can discharge its protected amount.
-- The original evidence and recognized cost never change.
CREATE FUNCTION public.listing_retention_remaining(p_account uuid) RETURNS numeric
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT coalesce(sum(CASE WHEN EXISTS(
 SELECT 1 FROM public.shipment_expenses e JOIN public.expense_payments p ON p.expense_id=e.id
 JOIN public.ledger_transactions t ON t.id=p.ledger_transaction_id
 JOIN public.shipments sh ON sh.id=e.shipment_id
 WHERE e.id=(item->>'expenseId')::uuid AND sh.listing_version_id=c.listing_version_id
 AND e.status='closed' AND e.version=(item->>'version')::integer+1
 AND e.actual_amount_cents=(item->>'outstandingCents')::bigint
 AND e.approved_by=(item->>'approverId')::uuid AND e.created_by=(item->>'makerId')::uuid
 AND e.evidence_version_id=(item->>'evidenceVersionId')::uuid
 AND p.amount_cents=e.actual_amount_cents AND p.created_by<>e.created_by
 AND t.status='posted' AND t.kind='shipment_expense_payment' AND t.reference=e.id::text
 AND t.idempotency_key='expense:'||e.id::text AND t.created_by=p.created_by AND t.reverses_transaction_id IS NULL
 AND (SELECT count(*) FROM public.ledger_entries x WHERE x.transaction_id=t.id)=2
 AND EXISTS(SELECT 1 FROM public.ledger_entries x WHERE x.transaction_id=t.id AND x.account_id=c.escrow_account_id AND x.amount_cents=-p.amount_cents)
 AND EXISTS(SELECT 1 FROM public.ledger_entries x JOIN public.ledger_accounts a ON a.id=x.account_id
 WHERE x.transaction_id=t.id AND x.account_id=p.external_account_id AND a.kind='external' AND x.amount_cents=p.amount_cents)
 AND NOT EXISTS(SELECT 1 FROM public.ledger_transactions z WHERE z.reverses_transaction_id=t.id AND z.status='posted')
 ) THEN 0 ELSE (item->>'outstandingCents')::numeric END),0)
 FROM public.listing_expense_retention_commitments c
 JOIN public.settlement_expense_liability_evidence e ON e.diagnostic_id=c.diagnostic_id
 CROSS JOIN LATERAL jsonb_array_elements(e.evidence->'items') item
 WHERE c.escrow_account_id=p_account AND (item->>'outstandingCents')::numeric>0
$$;
REVOKE ALL ON FUNCTION public.listing_retention_remaining(uuid) FROM PUBLIC;

CREATE FUNCTION public.guard_listing_expense_retention() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE l public.listings%ROWTYPE; d public.settlement_diagnostic_revisions%ROWTYPE;
 x public.settlement_v11_allocation_candidates%ROWTYPE; ev public.settlement_expense_liability_evidence%ROWTYPE;
 fresh jsonb; candidate jsonb; esc uuid; cash numeric;
BEGIN
 IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION 'retention requires READ COMMITTED' USING ERRCODE='25001'; END IF;
 IF NOT coalesce((SELECT value='true'::jsonb FROM public.system_settings WHERE key='finance.v11_retention_creation_enabled'),false)
 THEN RAISE EXCEPTION 'retention creation disabled' USING ERRCODE='55000'; END IF;
 PERFORM public.treasury_require_permission(NEW.authorized_by);
 -- Same listing-first order as expense writers, then only the listing escrow.
 -- No child-row/approval lock is acquired after the account lock.
 SELECT * INTO STRICT l FROM public.listings WHERE id=NEW.listing_id FOR UPDATE;
 SELECT a.id INTO STRICT esc FROM public.ledger_accounts a WHERE a.listing_id=l.id AND a.kind='escrow' FOR UPDATE;
 IF NEW.escrow_account_id<>esc OR NEW.listing_version_id IS DISTINCT FROM l.approved_version_id OR l.status<>'live'
 THEN RAISE EXCEPTION 'retention listing identity mismatch' USING ERRCODE='23514'; END IF;
 SELECT * INTO STRICT d FROM public.settlement_diagnostic_revisions WHERE id=NEW.diagnostic_id;
 SELECT * INTO STRICT x FROM public.settlement_v11_allocation_candidates WHERE diagnostic_id=d.id;
 SELECT * INTO STRICT ev FROM public.settlement_expense_liability_evidence WHERE diagnostic_id=d.id;
 IF d.listing_id<>l.id OR d.listing_version_id<>NEW.listing_version_id OR x.candidate_hash<>NEW.candidate_hash
 OR x.maker_id=NEW.authorized_by OR NOT EXISTS(SELECT 1 FROM public.settlement_v11_candidate_reviews rev
 WHERE rev.diagnostic_id=d.id AND rev.candidate_hash=x.candidate_hash AND rev.disposition='calculation_checked'
 AND rev.reviewer_id=NEW.authorized_by)
 THEN RAISE EXCEPTION 'independent exact retention authorization required' USING ERRCODE='42501'; END IF;
 -- Deliberately require an explicitly pinned, approved v1.1 rule; never opt an
 -- existing v1.0 or synthetic historical listing into the new policy.
 IF NOT EXISTS(SELECT 1 FROM public.listing_versions v JOIN public.financial_rule_versions r ON r.id=v.financial_rule_version_id
 WHERE v.id=l.approved_version_id AND r.id=x.financial_rule_version_id AND r.status='approved'
 AND r.calculation_version='SHEHNAT-FBR-001-v1.1' AND r.parameters->>'policy'='SHEHNAT-FBR-001-v1.1'
 AND r.effective_from<=statement_timestamp() AND (r.effective_to IS NULL OR r.effective_to>statement_timestamp()))
 THEN RAISE EXCEPTION 'approved pinned v1.1 rule required' USING ERRCODE='55000'; END IF;
 IF EXISTS(SELECT 1 FROM public.listing_cancellations q WHERE q.listing_id=l.id AND q.status IN ('proposed','approved','executed'))
 OR EXISTS(SELECT 1 FROM public.settlements s WHERE s.listing_id=l.id)
 THEN RAISE EXCEPTION 'retention lifecycle conflict' USING ERRCODE='40001'; END IF;
 fresh:=public.settlement_expense_liability_snapshot(l.id,l.approved_version_id);
 candidate:=public.build_settlement_v11_candidate(d.id);
 IF encode(sha256(convert_to(fresh::text,'UTF8')),'hex')<>ev.evidence_hash
 OR encode(sha256(convert_to(candidate::text,'UTF8')),'hex')<>x.candidate_hash
 OR (fresh->>'invalidEvidenceCount')::integer<>0 OR fresh->>'unpaidCostCents' IS DISTINCT FROM NEW.initial_cents::text
 THEN RAISE EXCEPTION 'retention source evidence changed' USING ERRCODE='40001'; END IF;
 SELECT balance_cents INTO STRICT cash FROM public.ledger_balances WHERE account_id=esc;
 IF cash<NEW.initial_cents THEN RAISE EXCEPTION 'insufficient retention cash; case approval required' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER guard_listing_expense_retention BEFORE INSERT ON public.listing_expense_retention_commitments
 FOR EACH ROW EXECUTE FUNCTION public.guard_listing_expense_retention();
REVOKE ALL ON FUNCTION public.guard_listing_expense_retention() FROM PUBLIC;

CREATE FUNCTION public.authorize_listing_expense_retention(p_actor uuid,p_diagnostic uuid,p_hash text,p_reason text) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE d public.settlement_diagnostic_revisions%ROWTYPE; e public.settlement_expense_liability_evidence%ROWTYPE;
 c public.listing_expense_retention_commitments%ROWTYPE;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_hash IS NULL OR p_hash !~ '^[0-9a-f]{64}$' OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000
 THEN RAISE EXCEPTION 'invalid retention authorization' USING ERRCODE='22023'; END IF;
 SELECT * INTO STRICT d FROM public.settlement_diagnostic_revisions WHERE id=p_diagnostic;
 PERFORM 1 FROM public.listings WHERE id=d.listing_id FOR UPDATE;
 SELECT * INTO c FROM public.listing_expense_retention_commitments WHERE listing_id=d.listing_id;
 IF FOUND THEN
  IF c.diagnostic_id<>d.id OR c.candidate_hash<>p_hash OR c.authorized_by<>p_actor OR c.reason<>btrim(p_reason)
  THEN RAISE EXCEPTION 'retention authorization conflict' USING ERRCODE='40001'; END IF;
 ELSE
  SELECT * INTO STRICT e FROM public.settlement_expense_liability_evidence WHERE diagnostic_id=d.id;
  INSERT INTO public.listing_expense_retention_commitments(listing_id,listing_version_id,escrow_account_id,diagnostic_id,candidate_hash,authorized_by,reason,initial_cents)
  VALUES(d.listing_id,d.listing_version_id,(e.evidence->>'escrowAccountId')::uuid,d.id,p_hash,p_actor,btrim(p_reason),(e.evidence->>'unpaidCostCents')::bigint)
  RETURNING * INTO c;
  INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
  VALUES(p_actor,'user','settlement.retention.authorize','listing',c.listing_id,jsonb_build_object('diagnosticId',c.diagnostic_id,'candidateHash',c.candidate_hash,'initialCents',c.initial_cents::text));
 END IF;
 RETURN jsonb_build_object('listingId',c.listing_id,'diagnosticId',c.diagnostic_id,'candidateHash',c.candidate_hash,'initialCents',c.initial_cents::text,
 'authorizedAt',c.created_at,'settlementApproved',false,'postingAuthorized',false);
END $$;
REVOKE ALL ON FUNCTION public.authorize_listing_expense_retention(uuid,uuid,text,text) FROM PUBLIC;

-- Extend the existing deferred ledger boundary with a separate constraint.
-- Runs under the same deterministic account locks. It does not lock listings,
-- requests or expenses and cannot invert existing account-to-domain ordering.
-- Protection is unconditional once a commitment exists, even if creation is disabled.
CREATE FUNCTION public.ledger_assert_listing_retention() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE a record; floor_cents numeric; balance numeric;
BEGIN
 FOR a IN SELECT DISTINCT la.id FROM public.ledger_entries e JOIN public.ledger_accounts la ON la.id=e.account_id
 WHERE e.transaction_id=NEW.id AND la.kind='escrow' ORDER BY la.id LOOP
  PERFORM id FROM public.ledger_accounts WHERE id=a.id FOR UPDATE;
  floor_cents:=public.listing_retention_remaining(a.id);
  IF floor_cents>0 THEN
   IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION 'retention ledger requires READ COMMITTED' USING ERRCODE='25001'; END IF;
   SELECT balance_cents INTO STRICT balance FROM public.ledger_balances WHERE account_id=a.id;
   IF balance<floor_cents THEN RAISE EXCEPTION 'listing expense retention floor violated' USING ERRCODE='23514'; END IF;
  END IF;
 END LOOP;
 RETURN NULL;
END $$;
REVOKE ALL ON FUNCTION public.ledger_assert_listing_retention() FROM PUBLIC;
CREATE CONSTRAINT TRIGGER ledger_listing_retention_check AFTER INSERT OR UPDATE ON public.ledger_transactions
 DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION public.ledger_assert_listing_retention();
-- No release/adjustment endpoint, no post-settlement expense adapter, no direct runtime grant.
COMMIT;
