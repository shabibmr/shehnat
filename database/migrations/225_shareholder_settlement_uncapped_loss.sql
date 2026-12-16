BEGIN;
SET LOCAL search_path=public,pg_catalog;
-- Applied identity is 225_shareholder_settlement_uncapped_loss.sql.
-- Prefix 223 is 223_equity_admin_capital_records.sql.
-- Owner decisions 16 Dec 2026, items 1-3. Gates stay false.
-- 1. Qualifying shareholder settlement: at least 75% of positive treasury
--    profit to the pinned shareholders, remainder to Reserve. Treasury keeps
--    its own loss. Odd cents stay with the existing v1.1 floor.
-- 2. Loss beyond invested capital: Treasury pays that excess to external
--    clearing after a distinct Finance proposal and Owner approval. Reserve
--    is not a source and its balance must be unchanged.
-- 3. A suspended or withdrawal-restricted party is still credited to their
--    wallet. Withdrawal requests stay blocked by the existing restriction check.

INSERT INTO public.system_settings(key,value,value_type,category,is_editable)
 VALUES('finance.v11_shareholder_settlement_enabled','false','boolean','finance',false);
CREATE FUNCTION public.v11_shareholder_settlement_enabled() RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT coalesce((SELECT value='true'::jsonb FROM public.system_settings WHERE key='finance.v11_shareholder_settlement_enabled'),false)
$$;
REVOKE ALL ON FUNCTION public.v11_shareholder_settlement_enabled() FROM PUBLIC,shehnat_api_trade;

INSERT INTO public.system_settings(key,value,value_type,category,is_editable)
 VALUES('finance.v11_uncapped_loss_absorption_enabled','false','boolean','finance',false);
CREATE FUNCTION public.v11_uncapped_loss_absorption_enabled() RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT coalesce((SELECT value='true'::jsonb FROM public.system_settings WHERE key='finance.v11_uncapped_loss_absorption_enabled'),false)
 AND public.internal_funding_enabled()
$$;
REVOKE ALL ON FUNCTION public.v11_uncapped_loss_absorption_enabled() FROM PUBLIC,shehnat_api_trade;

-- Decision 17. Look up the wallet only. Party status and withdrawal
-- restrictions are intentionally ignored here.
CREATE FUNCTION public.v11_settlement_payout_wallet(p_party uuid) RETURNS uuid
LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE wid uuid;
BEGIN
 IF p_party IS NULL THEN RAISE EXCEPTION 'settlement payout party required' USING ERRCODE='23514'; END IF;
 SELECT id INTO wid FROM public.ledger_accounts WHERE party_id=p_party AND kind='wallet';
 IF wid IS NULL THEN RAISE EXCEPTION 'settlement payout wallet missing' USING ERRCODE='23514'; END IF;
 RETURN wid;
END $$;
REVOKE ALL ON FUNCTION public.v11_settlement_payout_wallet(uuid) FROM PUBLIC,shehnat_api_trade;

-- p_bps NULL checks the 75% floor only. A pinned bps also requires the exact
-- floor split already produced by calculate_settlement_v11_reference.
CREATE FUNCTION public.v11_shareholder_split_ok(p_calc jsonb,p_bps integer) RETURNS boolean
LANGUAGE plpgsql IMMUTABLE SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE profit numeric; share numeric; reserve numeric; paid numeric; floor_share numeric;
BEGIN
 IF jsonb_typeof(p_calc) IS DISTINCT FROM 'object'
 OR coalesce(p_calc->>'treasuryProfit','') !~ '^-?(0|[1-9][0-9]{0,18})$'
 OR coalesce(p_calc->>'shareholder','') !~ '^(0|[1-9][0-9]{0,18})$'
 OR coalesce(p_calc->>'reserve','') !~ '^(0|[1-9][0-9]{0,18})$'
 OR jsonb_typeof(coalesce(p_calc->'shareholderBeneficiaries','[]'::jsonb)) IS DISTINCT FROM 'array'
 THEN RETURN false; END IF;
 profit:=(p_calc->>'treasuryProfit')::numeric; share:=(p_calc->>'shareholder')::numeric; reserve:=(p_calc->>'reserve')::numeric;
 IF EXISTS(SELECT 1 FROM jsonb_array_elements(p_calc->'shareholderBeneficiaries') a
  WHERE a->>'amount' !~ '^[1-9][0-9]{0,18}$' OR a->>'partyId' !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$')
 THEN RETURN false; END IF;
 SELECT coalesce(sum((a->>'amount')::numeric),0) INTO paid FROM jsonb_array_elements(p_calc->'shareholderBeneficiaries') a;
 IF share=0 AND reserve=0 THEN
  RETURN paid=0 AND (p_bps IS NULL OR (p_bps BETWEEN 7500 AND 10000 AND profit<=0));
 END IF;
 IF profit<=0 OR share+reserve<>profit OR paid<>share THEN RETURN false; END IF;
 floor_share:=div(profit*7500,10000);
 IF share<floor_share THEN RETURN false; END IF;
 IF p_bps IS NOT NULL AND (p_bps<7500 OR p_bps>10000 OR share<>div(profit*p_bps,10000) OR reserve<>profit-share) THEN RETURN false; END IF;
 RETURN true;
END $$;
REVOKE ALL ON FUNCTION public.v11_shareholder_split_ok(jsonb,integer) FROM PUBLIC,shehnat_api_trade;

CREATE FUNCTION public.v11_shareholder_case_admitted(p_evidence jsonb,p_calc jsonb,p_version uuid) RETURNS boolean
LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE flag jsonb; sh public.listing_shareholder_approvals%ROWTYPE; manager uuid;
BEGIN
 flag:=p_evidence#>'{snapshot,listing,shareholder_listing}';
 IF flag='false'::jsonb THEN RETURN true; END IF;
 IF flag IS DISTINCT FROM 'true'::jsonb OR NOT public.v11_shareholder_settlement_enabled() OR p_version IS NULL THEN RETURN false; END IF;
 SELECT * INTO sh FROM public.listing_shareholder_approvals WHERE listing_version_id=p_version;
 IF NOT FOUND OR sh.shareholder_share_bps<7500 OR sh.shareholder_share_bps>10000 THEN RETURN false; END IF;
 IF NOT public.v11_shareholder_split_ok(p_calc,sh.shareholder_share_bps) THEN RETURN false; END IF;
 SELECT l.manager_party_id INTO manager FROM public.listing_versions v JOIN public.listings l ON l.id=v.listing_id WHERE v.id=p_version;
 IF EXISTS(SELECT 1 FROM jsonb_array_elements(coalesce(p_calc->'shareholderBeneficiaries','[]'::jsonb)) a
  WHERE (a->>'partyId') IS DISTINCT FROM sh.buyer_party_id::text
  AND NOT (sh.manager_shareholder AND manager IS NOT NULL AND (a->>'partyId') IS NOT DISTINCT FROM manager::text))
 THEN RETURN false; END IF;
 RETURN true;
END $$;
REVOKE ALL ON FUNCTION public.v11_shareholder_case_admitted(jsonb,jsonb,uuid) FROM PUBLIC,shehnat_api_trade;

-- Same ordinary plan, plus shareholder wallets and the Reserve remainder.
-- A zero shareholder/reserve calculation is unchanged.
CREATE OR REPLACE FUNCTION public.v11_general_settlement_distribution_plan(p_calc jsonb,p_manager uuid,p_escrow uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE distributions jsonb; lines jsonb; total numeric; distributable numeric; missing integer; n integer;
BEGIN
 IF jsonb_typeof(p_calc) IS DISTINCT FROM 'object' OR jsonb_typeof(p_calc->'allocations') IS DISTINCT FROM 'array'
 OR jsonb_array_length(p_calc->'allocations') NOT BETWEEN 1 AND 5000
 OR coalesce(p_calc->>'state','') NOT IN ('calculated','zero_distribution_independent_approval_required')
 OR NOT public.v11_shareholder_split_ok(p_calc,NULL)
 OR p_manager IS NULL OR NOT EXISTS(SELECT 1 FROM public.ledger_accounts WHERE id=p_escrow AND kind='escrow')
 THEN RAISE EXCEPTION 'unsupported settlement distribution plan' USING ERRCODE='23514'; END IF;
 IF EXISTS(SELECT 1 FROM unnest(ARRAY[p_calc->>'distributable',p_calc->>'fee',p_calc->>'manager',p_calc->>'treasuryPayout',p_calc->>'participantPayout',p_calc->>'shareholder',p_calc->>'reserve']) x
 WHERE x IS NULL OR x !~ '^(0|[1-9][0-9]{0,18})$' OR x::numeric>9223372036854775807)
 OR EXISTS(SELECT 1 FROM jsonb_array_elements(p_calc->'allocations') a
 WHERE coalesce(a->>'source','') NOT IN ('investor','manager','treasury') OR a->>'id' IS NULL OR a->>'payout' IS NULL
 OR a->>'payout' !~ '^(0|[1-9][0-9]{0,18})$' OR (a->>'payout')::numeric>9223372036854775807
 OR (a->>'source'<>'treasury' AND a->>'partyId' IS NULL) OR (a->>'source'='treasury' AND a->>'partyId' IS NOT NULL)
 OR (a->>'source'='manager' AND a->>'partyId' IS DISTINCT FROM p_manager::text))
 OR (SELECT count(DISTINCT a->>'id') FROM jsonb_array_elements(p_calc->'allocations') a)<>jsonb_array_length(p_calc->'allocations')
 THEN RAISE EXCEPTION 'invalid settlement distribution inputs' USING ERRCODE='23514'; END IF;
 distributable:=(p_calc->>'distributable')::numeric;
 -- Treasury allocation payouts still include the shareholder and reserve slice.
 -- Cash to Treasury is treasuryPayout; that slice is redirected below.
 IF (SELECT coalesce(sum((a->>'payout')::numeric),0) FROM jsonb_array_elements(p_calc->'allocations') a WHERE a->>'source'='treasury')<>(p_calc->>'treasuryPayout')::numeric+(p_calc->>'shareholder')::numeric+(p_calc->>'reserve')::numeric
 OR (SELECT coalesce(sum((a->>'payout')::numeric),0) FROM jsonb_array_elements(p_calc->'allocations') a WHERE a->>'source'<>'treasury')<>(p_calc->>'participantPayout')::numeric
 OR (p_calc->>'participantPayout')::numeric+(p_calc->>'treasuryPayout')::numeric+(p_calc->>'shareholder')::numeric+(p_calc->>'reserve')::numeric+(p_calc->>'manager')::numeric+(p_calc->>'fee')::numeric<>distributable
 OR p_calc->'zeroDistribution' IS DISTINCT FROM to_jsonb(distributable=0)
 OR p_calc->'monetaryJournalRequired' IS DISTINCT FROM to_jsonb(distributable<>0)
 THEN RAISE EXCEPTION 'settlement distribution conservation failure' USING ERRCODE='23514'; END IF;
 WITH alloc AS (
 SELECT CASE WHEN a->>'source'='treasury' THEN 'treasury_capital_and_result' ELSE 'capital_and_result' END distribution_kind,
 (a->>'id')::uuid contribution_id,(a->>'partyId')::uuid party_id,
 CASE WHEN a->>'source'='treasury' THEN 'treasury' ELSE 'wallet' END account_kind,(a->>'payout')::numeric amount
 FROM jsonb_array_elements(p_calc->'allocations') a
 ), reduced AS (
 SELECT a.distribution_kind,a.contribution_id,a.party_id,a.account_kind,
  CASE WHEN a.distribution_kind<>'treasury_capital_and_result' THEN a.amount
  ELSE a.amount-greatest(0,least(a.amount,(p_calc->>'shareholder')::numeric+(p_calc->>'reserve')::numeric
   -(sum(a.amount) FILTER (WHERE a.distribution_kind='treasury_capital_and_result') OVER (ORDER BY a.contribution_id)-a.amount)))
  END amount
 FROM alloc a
 ), dest AS (
 SELECT * FROM reduced
 UNION ALL SELECT 'manager_share',NULL::uuid,p_manager,'wallet',(p_calc->>'manager')::numeric
 UNION ALL SELECT 'service_fee',NULL::uuid,NULL::uuid,'revenue',(p_calc->>'fee')::numeric
 UNION ALL SELECT 'shareholder_share',NULL::uuid,(b->>'partyId')::uuid,'wallet',(b->>'amount')::numeric
 FROM jsonb_array_elements(p_calc->'shareholderBeneficiaries') b
 UNION ALL SELECT 'reserve_share',NULL::uuid,NULL::uuid,'reserve',(p_calc->>'reserve')::numeric
 ), resolved AS (
 SELECT d.*,CASE WHEN d.account_kind='wallet' THEN public.v11_settlement_payout_wallet(d.party_id)
  ELSE (SELECT a.id FROM public.ledger_accounts a WHERE a.kind=d.account_kind AND a.party_id IS NULL) END account_id
 FROM dest d WHERE d.amount>0
 ) SELECT coalesce(jsonb_agg(jsonb_build_object('kind',distribution_kind,'contributionId',contribution_id,'partyId',party_id,
 'accountId',account_id,'amountCents',amount::bigint::text) ORDER BY distribution_kind,contribution_id,account_id),'[]'::jsonb),
 coalesce(sum(amount),0),count(*) FILTER(WHERE account_id IS NULL),count(*)
 INTO distributions,total,missing,n FROM resolved;
 IF missing<>0 OR total<>distributable OR (distributable>0 AND n<1)
 OR EXISTS(SELECT 1 FROM jsonb_array_elements(distributions) d JOIN public.ledger_accounts a ON a.id=(d->>'accountId')::uuid
  WHERE (d->>'kind' IN ('capital_and_result','manager_share','shareholder_share') AND a.kind<>'wallet')
  OR (d->>'kind'='reserve_share' AND a.kind<>'reserve')
  OR (d->>'kind' IN ('capital_and_result','manager_share','shareholder_share') AND a.party_id IS DISTINCT FROM (d->>'partyId')::uuid))
 THEN RAISE EXCEPTION 'missing destination or unbalanced settlement' USING ERRCODE='23514'; END IF;
 IF distributable=0 THEN lines:='[]'::jsonb;
 ELSE
  SELECT jsonb_agg(jsonb_build_object('account_id',account_id,'amount_cents',amount::text) ORDER BY account_id) INTO lines
  FROM (SELECT (d->>'accountId')::uuid account_id,sum((d->>'amountCents')::bigint) amount
  FROM jsonb_array_elements(distributions) d GROUP BY 1 UNION ALL SELECT p_escrow,-distributable) q;
  IF jsonb_array_length(lines) NOT BETWEEN 2 AND 10000 THEN RAISE EXCEPTION 'settlement journal capacity'; END IF;
 END IF;
 RETURN jsonb_build_object('distributions',distributions,'journalLines',lines,'distributableCents',distributable::text,
 'zeroDistribution',distributable=0,'monetaryJournalRequired',distributable<>0,'postingAuthorized',false);
END $$;
REVOKE ALL ON FUNCTION public.v11_general_settlement_distribution_plan(jsonb,uuid,uuid) FROM PUBLIC,shehnat_api_trade;

-- Admit a pinned shareholder listing into the existing ordinary approval and
-- execution checks. Shortfall preview keeps its own rejection.
DO $$
DECLARE src text; anchor constant text:=$a$OR p.evidence#>'{snapshot,listing,shareholder_listing}' IS DISTINCT FROM 'false'::jsonb$a$;
 fn text; n integer;
BEGIN
 FOREACH fn IN ARRAY ARRAY['public.prepare_v11_general_settlement_decision(uuid,uuid,text,text)','public.revalidate_v11_general_settlement_execution(uuid,uuid,text,text)'] LOOP
  src:=pg_get_functiondef(fn::regprocedure);
  n:=(length(src)-length(replace(src,anchor,'')))/length(anchor);
  IF n<>1 THEN RAISE EXCEPTION 'shareholder admission anchor missing in %',fn; END IF;
  EXECUTE replace(src,anchor,$n$OR NOT public.v11_shareholder_case_admitted(p.evidence, calc, d.listing_version_id)$n$);
 END LOOP;
END $$;

DO $$
DECLARE src text; anchor constant text:=$a$(calc->>'treasuryProfit')::bigint,0,0,snap$a$; n integer;
BEGIN
 src:=pg_get_functiondef('public.execute_v11_general_settlement(uuid,uuid,text,text)'::regprocedure);
 n:=(length(src)-length(replace(src,anchor,'')))/length(anchor);
 IF n<>1 THEN RAISE EXCEPTION 'shareholder execution amount anchor missing'; END IF;
 EXECUTE replace(src,anchor,$n$(calc->>'treasuryProfit')::bigint,(calc->>'shareholder')::bigint,(calc->>'reserve')::bigint,snap$n$);
END $$;

DO $$
DECLARE src text; anchor constant text:=$a$OR sv.shareholder_share_cents<>0 OR sv.reserve_share_cents<>0$a$; n integer;
BEGIN
 src:=pg_get_functiondef('public.assert_v11_execution_records(public.settlement_v11_execution_receipts)'::regprocedure);
 n:=(length(src)-length(replace(src,anchor,'')))/length(anchor);
 IF n<>1 THEN RAISE EXCEPTION 'shareholder execution assertion anchor missing'; END IF;
 EXECUTE replace(src,anchor,$n$OR sv.shareholder_share_cents::text IS DISTINCT FROM calc->>'shareholder' OR sv.reserve_share_cents::text IS DISTINCT FROM calc->>'reserve'$n$);
END $$;

CREATE OR REPLACE FUNCTION public.settlement_guard_distribution() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE a public.ledger_accounts%ROWTYPE; al public.settlement_allocations%ROWTYPE; c public.contributions%ROWTYPE; manager uuid;
BEGIN
 SELECT * INTO a FROM public.ledger_accounts WHERE id=NEW.destination_account_id;
 IF NEW.distribution_kind IN ('capital_and_result','manager_share','shareholder_share') THEN
  -- Wallet only. A frozen party keeps the credit; withdrawal stays blocked.
  IF a.kind<>'wallet' OR a.party_id IS DISTINCT FROM NEW.beneficiary_party_id THEN RAISE EXCEPTION 'beneficiary wallet required'; END IF;
 ELSIF (NEW.distribution_kind='treasury_capital_and_result' AND a.kind<>'treasury') OR (NEW.distribution_kind='service_fee' AND a.kind<>'revenue') OR (NEW.distribution_kind='reserve_share' AND a.kind<>'reserve') THEN RAISE EXCEPTION 'platform account mismatch';
 END IF;
 IF NEW.allocation_id IS NOT NULL THEN
  SELECT * INTO al FROM public.settlement_allocations WHERE id=NEW.allocation_id;
  SELECT * INTO c FROM public.contributions WHERE id=al.contribution_id;
  IF c.source='treasury' THEN
   IF NEW.distribution_kind<>'treasury_capital_and_result' OR NEW.amount_cents>al.payout_cents THEN RAISE EXCEPTION 'treasury distribution mismatch'; END IF;
  ELSE
   IF NEW.distribution_kind<>'capital_and_result' OR NEW.beneficiary_party_id IS DISTINCT FROM c.party_id OR NEW.amount_cents<>al.payout_cents THEN RAISE EXCEPTION 'participant distribution mismatch'; END IF;
  END IF;
 END IF;
 IF NEW.distribution_kind='manager_share' THEN
  SELECT l.manager_party_id INTO manager FROM public.settlement_versions v JOIN public.listings l ON l.id=v.listing_id WHERE v.id=NEW.settlement_version_id;
  IF NEW.beneficiary_party_id IS DISTINCT FROM manager THEN RAISE EXCEPTION 'manager beneficiary mismatch'; END IF;
 END IF;
 RETURN NEW;
END $$;

-- Treasury debit, external credit. Reserve is loaded only so it can be rejected.
CREATE FUNCTION public.v11_uncapped_loss_lines(p_amount bigint) RETURNS jsonb
LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE treasury uuid; external uuid; reserve uuid; lines jsonb;
BEGIN
 IF p_amount IS NULL OR p_amount<=0 THEN RAISE EXCEPTION 'invalid uncapped loss amount' USING ERRCODE='22023'; END IF;
 SELECT id INTO STRICT treasury FROM public.ledger_accounts WHERE code='platform:treasury' AND kind='treasury';
 SELECT id INTO STRICT external FROM public.ledger_accounts WHERE code='external:clearing' AND kind='external';
 SELECT id INTO STRICT reserve FROM public.ledger_accounts WHERE code='platform:reserve' AND kind='reserve';
 IF treasury=reserve OR external=reserve THEN RAISE EXCEPTION 'reserve account cannot fund an uncapped loss' USING ERRCODE='23514'; END IF;
 SELECT jsonb_agg(jsonb_build_object('account_id',account_id,'amount_cents',amount_cents::text) ORDER BY account_id)
 INTO lines FROM (VALUES(treasury,-p_amount),(external,p_amount)) v(account_id,amount_cents);
 IF EXISTS(SELECT 1 FROM jsonb_array_elements(lines) x WHERE (x->>'account_id')::uuid=reserve) THEN
  RAISE EXCEPTION 'reserve account cannot fund an uncapped loss' USING ERRCODE='23514'; END IF;
 RETURN lines;
END $$;
REVOKE ALL ON FUNCTION public.v11_uncapped_loss_lines(bigint) FROM PUBLIC,shehnat_api_trade;

CREATE TABLE public.settlement_v11_uncapped_loss_requests(
 diagnostic_id uuid PRIMARY KEY REFERENCES public.settlement_v11_allocation_candidates(diagnostic_id),
 listing_id uuid NOT NULL REFERENCES public.listings(id),
 shortfall_cents bigint NOT NULL CHECK(shortfall_cents>0),
 maker_id uuid NOT NULL REFERENCES public.users(id),
 reason text NOT NULL CHECK(length(btrim(reason)) BETWEEN 1 AND 1000),
 plan_hash text NOT NULL CHECK(plan_hash ~ '^[0-9a-f]{64}$'),
 created_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE TABLE public.settlement_v11_uncapped_loss_executions(
 diagnostic_id uuid PRIMARY KEY REFERENCES public.settlement_v11_uncapped_loss_requests(diagnostic_id),
 plan_hash text NOT NULL CHECK(plan_hash ~ '^[0-9a-f]{64}$'),
 approved_by uuid NOT NULL REFERENCES public.users(id),
 approval_reason text NOT NULL CHECK(length(btrim(approval_reason)) BETWEEN 1 AND 1000),
 journal_id uuid NOT NULL UNIQUE REFERENCES public.ledger_transactions(id),
 reserve_balance_cents bigint NOT NULL CHECK(reserve_balance_cents>=0),
 executed_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
ALTER TABLE public.settlement_v11_uncapped_loss_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.settlement_v11_uncapped_loss_executions ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.settlement_v11_uncapped_loss_requests,public.settlement_v11_uncapped_loss_executions
 FROM PUBLIC,shehnat_api_trade,shehnat_api_staff_review,shehnat_api_onboarding;
CREATE TRIGGER immutable_v11_uncapped_loss_request BEFORE UPDATE OR DELETE ON public.settlement_v11_uncapped_loss_requests
 FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_v11_uncapped_loss_request_truncate BEFORE TRUNCATE ON public.settlement_v11_uncapped_loss_requests
 FOR EACH STATEMENT EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_v11_uncapped_loss_execution BEFORE UPDATE OR DELETE ON public.settlement_v11_uncapped_loss_executions
 FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_v11_uncapped_loss_execution_truncate BEFORE TRUNCATE ON public.settlement_v11_uncapped_loss_executions
 FOR EACH STATEMENT EXECUTE FUNCTION public.common_reject_mutation();

CREATE FUNCTION public.v11_uncapped_loss_hash(p_diagnostic uuid,p_listing uuid,p_maker uuid,p_shortfall bigint,p_reason text)
RETURNS text LANGUAGE sql IMMUTABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT encode(sha256(convert_to(jsonb_build_object('policy','SHEHNAT-FBR-001-v1.1','diagnosticId',p_diagnostic,
 'listingId',p_listing,'makerId',p_maker,'shortfallCents',p_shortfall::text,'reason',p_reason,'reserveUntouched',true)::text,'UTF8')),'hex')
$$;
REVOKE ALL ON FUNCTION public.v11_uncapped_loss_hash(uuid,uuid,uuid,bigint,text) FROM PUBLIC,shehnat_api_trade;

CREATE FUNCTION public.lock_v11_uncapped_loss(p_diagnostic uuid) RETURNS void
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp SET lock_timeout='1s' AS $$
DECLARE tab text; n integer;
BEGIN
 IF current_setting('transaction_isolation')<>'read committed' OR p_diagnostic IS NULL
 THEN RAISE EXCEPTION 'uncapped loss absorption requires READ COMMITTED' USING ERRCODE='25001'; END IF;
 IF NOT pg_try_advisory_xact_lock_shared(hashtextextended('shehnat:v11:writer-truncate',169))
 THEN RAISE EXCEPTION 'uncapped loss maintenance busy' USING ERRCODE='55P03'; END IF;
 FOR tab IN SELECT unnest(ARRAY['ledger_accounts','ledger_entries','ledger_transactions','permissions',
 'role_permissions','roles','system_settings','user_roles','users']::text[]) ORDER BY 1 LOOP
  EXECUTE format('LOCK TABLE public.%I IN %s MODE NOWAIT',tab,
   CASE WHEN tab IN ('ledger_entries','ledger_transactions') THEN 'ROW EXCLUSIVE' ELSE 'SHARE' END);
 END LOOP;
 IF NOT pg_try_advisory_xact_lock(hashtextextended('treasury-uncapped-loss-v11:'||p_diagnostic::text,0))
 THEN RAISE EXCEPTION 'uncapped loss journal key busy' USING ERRCODE='55P03'; END IF;
 PERFORM a.id FROM public.ledger_accounts a
 WHERE (a.code='platform:treasury' AND a.kind='treasury') OR (a.code='platform:reserve' AND a.kind='reserve')
 OR (a.code='external:clearing' AND a.kind='external')
 ORDER BY a.id FOR UPDATE OF a NOWAIT;
 GET DIAGNOSTICS n=ROW_COUNT;
 IF n<>3 THEN RAISE EXCEPTION 'Treasury, Reserve and external accounts required' USING ERRCODE='23514'; END IF;
END $$;
REVOKE ALL ON FUNCTION public.lock_v11_uncapped_loss(uuid) FROM PUBLIC,shehnat_api_trade;

CREATE FUNCTION public.v11_uncapped_loss_shortfall(p_diagnostic uuid)
RETURNS TABLE(listing_id uuid,shortfall_cents bigint)
LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE cand public.settlement_v11_allocation_candidates%ROWTYPE; diag public.settlement_diagnostic_revisions%ROWTYPE; calc jsonb; shortfall numeric;
BEGIN
 SELECT * INTO cand FROM public.settlement_v11_allocation_candidates WHERE diagnostic_id=p_diagnostic;
 IF NOT FOUND THEN RAISE EXCEPTION 'uncapped loss candidate required' USING ERRCODE='P0002'; END IF;
 SELECT * INTO STRICT diag FROM public.settlement_diagnostic_revisions WHERE id=cand.diagnostic_id;
 calc:=cand.candidate->'calculation';
 IF calc->>'state' IS DISTINCT FROM 'exceptional_loss_review_required' OR calc->>'shortfall' !~ '^[1-9][0-9]{0,18}$'
 THEN RAISE EXCEPTION 'uncapped loss requires a loss beyond capital' USING ERRCODE='23514'; END IF;
 shortfall:=(calc->>'shortfall')::numeric;
 IF calc->>'escrow' !~ '^(0|[1-9][0-9]{0,18})$' OR calc->>'retained' !~ '^[1-9][0-9]{0,18}$'
 OR (calc->>'retained')::numeric-(calc->>'escrow')::numeric<>shortfall
 THEN RAISE EXCEPTION 'uncapped loss shortfall mismatch' USING ERRCODE='23514'; END IF;
 listing_id:=diag.listing_id; shortfall_cents:=shortfall::bigint; RETURN NEXT;
END $$;
REVOKE ALL ON FUNCTION public.v11_uncapped_loss_shortfall(uuid) FROM PUBLIC,shehnat_api_trade;

CREATE FUNCTION public.propose_v11_uncapped_loss(p_actor uuid,p_diagnostic uuid,p_reason text) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp SET lock_timeout='1s' AS $$
DECLARE req public.settlement_v11_uncapped_loss_requests%ROWTYPE; digest text; clean text; listing uuid; shortfall bigint;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 clean:=btrim(coalesce(p_reason,''));
 IF p_diagnostic IS NULL OR length(clean) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid uncapped loss proposal' USING ERRCODE='22023'; END IF;
 PERFORM public.lock_v11_uncapped_loss(p_diagnostic);
 PERFORM public.treasury_require_permission(p_actor);
 SELECT s.listing_id,s.shortfall_cents INTO STRICT listing,shortfall FROM public.v11_uncapped_loss_shortfall(p_diagnostic) s;
 digest:=public.v11_uncapped_loss_hash(p_diagnostic,listing,p_actor,shortfall,clean);
 SELECT * INTO req FROM public.settlement_v11_uncapped_loss_requests WHERE diagnostic_id=p_diagnostic;
 IF FOUND THEN
  IF req.plan_hash IS DISTINCT FROM digest OR req.maker_id<>p_actor OR req.shortfall_cents<>shortfall
  THEN RAISE EXCEPTION 'uncapped loss proposal conflict' USING ERRCODE='40001'; END IF;
 ELSE
  INSERT INTO public.settlement_v11_uncapped_loss_requests(diagnostic_id,listing_id,shortfall_cents,maker_id,reason,plan_hash)
  VALUES(p_diagnostic,listing,shortfall,p_actor,clean,digest) RETURNING * INTO req;
  INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
  VALUES(p_actor,'user','treasury_loss.propose','uncapped_loss',req.diagnostic_id,
   jsonb_build_object('planHash',req.plan_hash,'shortfallCents',req.shortfall_cents::text,'listingId',req.listing_id,'reserveUntouched',true));
 END IF;
 RETURN jsonb_build_object('diagnosticId',req.diagnostic_id,'listingId',req.listing_id,'planHash',req.plan_hash,
 'shortfallCents',req.shortfall_cents::text,'makerId',req.maker_id,'reserveUntouched',true,'postingAuthorized',false);
END $$;
REVOKE ALL ON FUNCTION public.propose_v11_uncapped_loss(uuid,uuid,text) FROM PUBLIC,shehnat_api_trade;

CREATE FUNCTION public.assert_v11_uncapped_loss_execution(p_execution public.settlement_v11_uncapped_loss_executions) RETURNS void
LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE req public.settlement_v11_uncapped_loss_requests%ROWTYPE; jr public.ledger_transactions%ROWTYPE; actual jsonb; reserve uuid;
BEGIN
 SELECT * INTO STRICT req FROM public.settlement_v11_uncapped_loss_requests WHERE diagnostic_id=p_execution.diagnostic_id;
 SELECT * INTO STRICT jr FROM public.ledger_transactions WHERE id=p_execution.journal_id;
 SELECT id INTO STRICT reserve FROM public.ledger_accounts WHERE code='platform:reserve' AND kind='reserve';
 SELECT jsonb_agg(jsonb_build_object('account_id',e.account_id,'amount_cents',e.amount_cents::text) ORDER BY e.account_id)
 INTO actual FROM public.ledger_entries e WHERE e.transaction_id=jr.id;
 IF p_execution.approved_by=req.maker_id OR p_execution.plan_hash IS DISTINCT FROM req.plan_hash
 OR jr.status<>'posted' OR jr.kind<>'treasury_uncapped_loss_v11' OR jr.created_by IS DISTINCT FROM p_execution.approved_by
 OR jr.reference IS DISTINCT FROM req.diagnostic_id::text
 OR jr.idempotency_key IS DISTINCT FROM 'treasury-uncapped-loss-v11:'||req.diagnostic_id::text
 OR jr.memo IS DISTINCT FROM p_execution.approval_reason OR jr.reverses_transaction_id IS NOT NULL
 OR actual IS DISTINCT FROM public.v11_uncapped_loss_lines(req.shortfall_cents)
 OR EXISTS(SELECT 1 FROM public.ledger_entries e WHERE e.transaction_id=jr.id AND e.account_id=reserve)
 OR EXISTS(SELECT 1 FROM public.ledger_transactions j WHERE j.reverses_transaction_id=jr.id AND j.status='posted')
 THEN RAISE EXCEPTION 'uncapped loss execution journal mismatch' USING ERRCODE='23514'; END IF;
END $$;
REVOKE ALL ON FUNCTION public.assert_v11_uncapped_loss_execution(public.settlement_v11_uncapped_loss_executions) FROM PUBLIC,shehnat_api_trade;

CREATE FUNCTION public.guard_v11_uncapped_loss_execution() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp SET lock_timeout='1s' AS $$
DECLARE req public.settlement_v11_uncapped_loss_requests%ROWTYPE;
BEGIN
 PERFORM public.lock_v11_uncapped_loss(NEW.diagnostic_id);
 IF NOT public.v11_uncapped_loss_absorption_enabled() THEN RAISE EXCEPTION 'uncapped loss absorption disabled' USING ERRCODE='55000'; END IF;
 SELECT * INTO STRICT req FROM public.settlement_v11_uncapped_loss_requests WHERE diagnostic_id=NEW.diagnostic_id;
 PERFORM public.treasury_require_permission(req.maker_id);
 PERFORM public.treasury_require_permission(NEW.approved_by);
 IF NOT public.common_is_owner(NEW.approved_by) OR NEW.approved_by=req.maker_id
 THEN RAISE EXCEPTION 'independent Owner and Finance approval required' USING ERRCODE='42501'; END IF;
 PERFORM public.assert_v11_uncapped_loss_execution(NEW);
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.guard_v11_uncapped_loss_execution() FROM PUBLIC,shehnat_api_trade;
CREATE TRIGGER guard_v11_uncapped_loss_execution BEFORE INSERT ON public.settlement_v11_uncapped_loss_executions
 FOR EACH ROW EXECUTE FUNCTION public.guard_v11_uncapped_loss_execution();

CREATE FUNCTION public.approve_execute_v11_uncapped_loss(p_actor uuid,p_diagnostic uuid,p_hash text,p_reason text) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp SET lock_timeout='1s' AS $$
DECLARE req public.settlement_v11_uncapped_loss_requests%ROWTYPE; ex public.settlement_v11_uncapped_loss_executions%ROWTYPE;
 lines jsonb; journal uuid; reserve uuid; reserve_balance bigint; clean text; listing uuid; shortfall bigint;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 clean:=btrim(coalesce(p_reason,''));
 IF p_diagnostic IS NULL OR p_hash IS NULL OR p_hash !~ '^[0-9a-f]{64}$' OR length(clean) NOT BETWEEN 1 AND 1000
 THEN RAISE EXCEPTION 'invalid uncapped loss approval' USING ERRCODE='22023'; END IF;
 IF NOT public.v11_uncapped_loss_absorption_enabled() THEN RAISE EXCEPTION 'uncapped loss absorption disabled' USING ERRCODE='55000'; END IF;
 PERFORM public.lock_v11_uncapped_loss(p_diagnostic);
 IF NOT public.v11_uncapped_loss_absorption_enabled() THEN RAISE EXCEPTION 'uncapped loss absorption disabled' USING ERRCODE='55000'; END IF;
 SELECT * INTO STRICT req FROM public.settlement_v11_uncapped_loss_requests WHERE diagnostic_id=p_diagnostic;
 PERFORM public.treasury_require_permission(req.maker_id);
 PERFORM public.treasury_require_permission(p_actor);
 IF NOT public.common_is_owner(p_actor) OR p_actor=req.maker_id
 THEN RAISE EXCEPTION 'independent Owner and Finance approval required' USING ERRCODE='42501'; END IF;
 IF req.plan_hash IS DISTINCT FROM p_hash THEN RAISE EXCEPTION 'uncapped loss plan mismatch' USING ERRCODE='40001'; END IF;
 SELECT s.listing_id,s.shortfall_cents INTO STRICT listing,shortfall FROM public.v11_uncapped_loss_shortfall(p_diagnostic) s;
 IF listing<>req.listing_id OR shortfall<>req.shortfall_cents THEN RAISE EXCEPTION 'uncapped loss source changed' USING ERRCODE='40001'; END IF;
 SELECT * INTO ex FROM public.settlement_v11_uncapped_loss_executions WHERE diagnostic_id=p_diagnostic;
 IF FOUND THEN
  IF ex.approved_by IS DISTINCT FROM p_actor OR ex.approval_reason IS DISTINCT FROM clean
  THEN RAISE EXCEPTION 'uncapped loss approval conflict' USING ERRCODE='40001'; END IF;
  PERFORM public.assert_v11_uncapped_loss_execution(ex);
 ELSE
  SELECT id INTO STRICT reserve FROM public.ledger_accounts WHERE code='platform:reserve' AND kind='reserve';
  reserve_balance:=coalesce((SELECT balance_cents FROM public.ledger_balances WHERE account_id=reserve),0);
  lines:=public.v11_uncapped_loss_lines(req.shortfall_cents);
  journal:=public.ledger_post('treasury_uncapped_loss_v11','treasury-uncapped-loss-v11:'||req.diagnostic_id::text,lines,req.diagnostic_id::text,clean,p_actor);
  IF coalesce((SELECT balance_cents FROM public.ledger_balances WHERE account_id=reserve),0)<>reserve_balance
  THEN RAISE EXCEPTION 'Reserve balance changed during uncapped loss' USING ERRCODE='23514'; END IF;
  INSERT INTO public.settlement_v11_uncapped_loss_executions(diagnostic_id,plan_hash,approved_by,approval_reason,journal_id,reserve_balance_cents)
  VALUES(req.diagnostic_id,req.plan_hash,p_actor,clean,journal,reserve_balance) RETURNING * INTO ex;
  INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
  VALUES(p_actor,'user','treasury_loss.approve_execute','uncapped_loss',req.diagnostic_id,
   jsonb_build_object('planHash',req.plan_hash,'makerId',req.maker_id,'shortfallCents',req.shortfall_cents::text,'journalId',journal,'reserveUntouched',true));
 END IF;
 RETURN jsonb_build_object('diagnosticId',req.diagnostic_id,'planHash',req.plan_hash,'shortfallCents',req.shortfall_cents::text,
 'approvedBy',ex.approved_by,'journalId',ex.journal_id,'reserveBalanceCents',ex.reserve_balance_cents::text,'reserveUntouched',true,'executedAt',ex.executed_at);
END $$;
REVOKE ALL ON FUNCTION public.approve_execute_v11_uncapped_loss(uuid,uuid,text,text) FROM PUBLIC,shehnat_api_trade;

CREATE FUNCTION public.check_v11_uncapped_loss_journal() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF NEW.status='posted' AND NEW.kind='treasury_uncapped_loss_v11'
 AND NOT EXISTS(SELECT 1 FROM public.settlement_v11_uncapped_loss_executions WHERE journal_id=NEW.id)
 THEN RAISE EXCEPTION 'uncapped loss journal requires execution receipt' USING ERRCODE='23514'; END IF;
 IF NEW.status='posted' AND NEW.reverses_transaction_id IS NOT NULL
 AND EXISTS(SELECT 1 FROM public.settlement_v11_uncapped_loss_executions WHERE journal_id=NEW.reverses_transaction_id)
 THEN RAISE EXCEPTION 'uncapped loss reversal requires an approved correction' USING ERRCODE='23514'; END IF;
 RETURN NULL;
END $$;
REVOKE ALL ON FUNCTION public.check_v11_uncapped_loss_journal() FROM PUBLIC,shehnat_api_trade;
CREATE CONSTRAINT TRIGGER check_v11_uncapped_loss_journal AFTER INSERT OR UPDATE ON public.ledger_transactions
 DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION public.check_v11_uncapped_loss_journal();
COMMIT;
