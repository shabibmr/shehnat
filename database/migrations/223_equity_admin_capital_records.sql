BEGIN;
-- POL-11 (owner decisions 2026-12-16, #24): the Equity tab is read-only for v1 and
-- shows balances and history that Admin manages. These are owner-recorded, append-only
-- statements of an investor's capital. They are NOT ledger postings: nothing here moves
-- money, posts a journal, or calculates ownership, profit or entitlement.
CREATE TABLE public.equity_capital_entries (
 id uuid PRIMARY KEY DEFAULT uuidv7(),
 party_id uuid NOT NULL REFERENCES public.parties(id),
 entry_kind text NOT NULL CHECK (entry_kind IN ('opening_balance','contribution','withdrawal','adjustment')),
 amount_cents bigint NOT NULL CHECK (amount_cents<>0),
 effective_date date NOT NULL,
 reason text NOT NULL CHECK (length(btrim(reason)) BETWEEN 1 AND 1000),
 recorded_by uuid NOT NULL REFERENCES public.users(id),
 recorded_at timestamptz NOT NULL DEFAULT now(),
 CHECK ((entry_kind IN ('opening_balance','contribution') AND amount_cents>0) OR (entry_kind='withdrawal' AND amount_cents<0) OR entry_kind='adjustment')
);
CREATE INDEX equity_capital_entries_party_id_idx ON public.equity_capital_entries(party_id,id DESC);
CREATE FUNCTION public.reject_equity_capital_change() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN RAISE EXCEPTION 'equity capital records are append-only'; END $$;
CREATE TRIGGER equity_capital_entries_append_only BEFORE UPDATE OR DELETE ON public.equity_capital_entries
 FOR EACH ROW EXECUTE FUNCTION public.reject_equity_capital_change();
CREATE TRIGGER equity_capital_entries_no_truncate BEFORE TRUNCATE ON public.equity_capital_entries
 FOR EACH STATEMENT EXECUTE FUNCTION public.reject_equity_capital_change();
REVOKE ALL ON public.equity_capital_entries FROM PUBLIC;

-- Owner records one capital entry for a current shareholder. The balance may never go negative.
CREATE FUNCTION public.owner_equity_capital_record(p_actor uuid,p_party uuid,p_kind text,p_amount_cents bigint,p_effective_date date,p_reason text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE balance numeric; e public.equity_capital_entries%ROWTYPE;
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner_required' USING ERRCODE='42501'; END IF;
 IF p_kind IS NULL OR p_kind NOT IN ('opening_balance','contribution','withdrawal','adjustment') OR p_amount_cents IS NULL OR p_amount_cents=0
  OR p_effective_date IS NULL OR p_effective_date>current_date OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000
  OR (p_kind IN ('opening_balance','contribution') AND p_amount_cents<0) OR (p_kind='withdrawal' AND p_amount_cents>0)
 THEN RAISE EXCEPTION 'invalid equity capital command' USING ERRCODE='22023'; END IF;
 PERFORM 1 FROM public.parties WHERE id=p_party FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.party_roles WHERE party_id=p_party AND role_code='shareholder' AND status='active') THEN
  RAISE EXCEPTION 'shareholder_not_eligible' USING ERRCODE='23514'; END IF;
 SELECT coalesce(sum(amount_cents),0)+p_amount_cents INTO balance FROM public.equity_capital_entries WHERE party_id=p_party;
 IF balance<0 OR balance>9223372036854775807 THEN RAISE EXCEPTION 'invalid equity capital balance' USING ERRCODE='23514'; END IF;
 INSERT INTO public.equity_capital_entries(party_id,entry_kind,amount_cents,effective_date,reason,recorded_by)
  VALUES(p_party,p_kind,p_amount_cents,p_effective_date,btrim(p_reason),p_actor) RETURNING * INTO e;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
  VALUES(p_actor,'user','equity_capital.recorded','equity_capital_entry',e.id,jsonb_build_object('partyId',p_party,'kind',p_kind,'amountCents',p_amount_cents::text,'effectiveDate',p_effective_date,'reason',btrim(p_reason)));
 RETURN jsonb_build_object('id',e.id,'partyId',p_party,'entryKind',e.entry_kind,'amountCents',e.amount_cents::text,'balanceCents',balance::bigint::text);
END $$;

-- An eligible shareholder reads only their own recorded balance and history.
CREATE FUNCTION public.investor_equity_capital(p_actor uuid,p_before uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pt uuid; records jsonb; total numeric;
BEGIN
 IF NOT public.investor_equity_eligible(p_actor) THEN RAISE EXCEPTION 'equity access denied' USING ERRCODE='42501'; END IF;
 SELECT id INTO pt FROM public.parties WHERE user_id=p_actor;
 SELECT coalesce(sum(amount_cents),0) INTO total FROM public.equity_capital_entries WHERE party_id=pt;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id DESC),'[]'::jsonb) INTO records
 FROM (SELECT x.id,x.entry_kind,x.amount_cents::text,x.effective_date,x.recorded_at
  FROM public.equity_capital_entries x WHERE x.party_id=pt AND (p_before IS NULL OR x.id<p_before) ORDER BY x.id DESC LIMIT 51) q;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(records)>50 THEN records-50 ELSE records END,
 'nextCursor',CASE WHEN jsonb_array_length(records)>50 THEN records->49->>'id' ELSE NULL END,
 'balanceCents',total::bigint::text,'currency','USD','source','admin_recorded','ledgerPosted',false);
END $$;
REVOKE ALL ON FUNCTION public.owner_equity_capital_record(uuid,uuid,text,bigint,date,text),public.investor_equity_capital(uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.owner_equity_capital_record(uuid,uuid,text,bigint,date,text) TO shehnat_api_staff_review;
GRANT EXECUTE ON FUNCTION public.investor_equity_capital(uuid,uuid) TO shehnat_api_trade;
COMMIT;
