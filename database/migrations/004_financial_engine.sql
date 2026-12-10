BEGIN;
SET LOCAL search_path=public,pg_catalog;
CREATE TABLE ledger_accounts (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  code text NOT NULL UNIQUE,
  kind text NOT NULL CHECK (kind IN ('wallet','escrow','withdrawal_hold','compliance_hold','treasury','reserve','revenue','external')),
  party_id uuid REFERENCES parties(id),
  currency_code char(3) NOT NULL DEFAULT 'USD' CHECK(currency_code='USD'),
  allow_negative boolean GENERATED ALWAYS AS (kind='external') STORED,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK ((kind IN ('wallet','withdrawal_hold','compliance_hold'))=(party_id IS NOT NULL))
);

CREATE TABLE ledger_transactions (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  kind text NOT NULL CHECK(length(btrim(kind))>0),
  reference text,
  idempotency_key text NOT NULL UNIQUE CHECK(length(idempotency_key) BETWEEN 1 AND 200),
  request_payload jsonb NOT NULL,
  memo text,
  created_by uuid REFERENCES users(id),
  reverses_transaction_id uuid UNIQUE REFERENCES ledger_transactions(id),
  status text NOT NULL DEFAULT 'building' CHECK(status IN ('building','posted')),
  created_at timestamptz NOT NULL DEFAULT now(),
  posted_at timestamptz,
  CHECK ((status='posted')=(posted_at IS NOT NULL))
);

CREATE TABLE ledger_entries (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  transaction_id uuid NOT NULL REFERENCES ledger_transactions(id),
  account_id uuid NOT NULL REFERENCES ledger_accounts(id),
  amount_cents bigint NOT NULL CHECK(amount_cents<>0 AND amount_cents > '-9223372036854775808'::bigint),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(transaction_id,account_id)
);

CREATE TABLE fund_holds (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  party_id uuid NOT NULL REFERENCES parties(id),
  hold_type text NOT NULL CHECK(hold_type IN ('withdrawal','compliance')),
  amount_cents bigint NOT NULL CHECK(amount_cents>0),
  wallet_account_id uuid NOT NULL REFERENCES ledger_accounts(id),
  hold_account_id uuid NOT NULL REFERENCES ledger_accounts(id),
  hold_transaction_id uuid NOT NULL UNIQUE REFERENCES ledger_transactions(id),
  resolution_transaction_id uuid UNIQUE REFERENCES ledger_transactions(id),
  status text NOT NULL DEFAULT 'held' CHECK(status IN ('held','released','consumed')),
  reason text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  resolved_at timestamptz,
  CHECK(wallet_account_id<>hold_account_id),
  CHECK ((status='held')=(resolution_transaction_id IS NULL AND resolved_at IS NULL)),
  CHECK (status='held' OR (resolution_transaction_id IS NOT NULL AND resolved_at IS NOT NULL))
);

CREATE TABLE ledger_reconciliations (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  kind text NOT NULL CHECK(kind IN ('internal','external')),
  status text NOT NULL CHECK(status IN ('matched','exception')),
  as_of timestamptz NOT NULL,
  report jsonb NOT NULL CHECK(jsonb_typeof(report)='object'),
  performed_by uuid REFERENCES users(id),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE payment_requests (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  party_id uuid NOT NULL REFERENCES parties(id),
  provider_code text NOT NULL CHECK(length(btrim(provider_code))>0),
  merchant_reference text NOT NULL UNIQUE,
  amount_cents bigint NOT NULL CHECK(amount_cents>0),
  currency_code char(3) NOT NULL DEFAULT 'USD' CHECK(currency_code='USD'),
  status text NOT NULL DEFAULT 'pending' CHECK(status IN ('pending','processing','credited','failed','expired','review')),
  created_at timestamptz NOT NULL DEFAULT now(),
  expires_at timestamptz,
  version integer NOT NULL DEFAULT 1 CHECK(version>0)
);

CREATE TABLE payment_transactions (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  payment_request_id uuid NOT NULL REFERENCES payment_requests(id),
  provider_code text NOT NULL,
  provider_transaction_ref text NOT NULL,
  amount_cents bigint NOT NULL CHECK(amount_cents>0),
  fee_cents bigint NOT NULL DEFAULT 0 CHECK(fee_cents>=0),
  currency_code char(3) NOT NULL DEFAULT 'USD' CHECK(currency_code='USD'),
  status text NOT NULL CHECK(status IN ('confirmed','credited','review','failed')),
  ledger_transaction_id uuid UNIQUE REFERENCES ledger_transactions(id),
  confirmed_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(provider_code,provider_transaction_ref),
  CHECK ((status='credited')=(ledger_transaction_id IS NOT NULL))
);

CREATE TABLE payment_webhook_events (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  provider_code text NOT NULL,
  provider_event_id text NOT NULL,
  payload_hash char(64) NOT NULL CHECK(payload_hash ~ '^[0-9a-f]{64}$'),
  payload_encrypted bytea,
  encryption_key_id text,
  signature_verified boolean NOT NULL CHECK(signature_verified),
  status text NOT NULL DEFAULT 'received' CHECK(status IN ('received','processed','review','failed')),
  payment_transaction_id uuid REFERENCES payment_transactions(id),
  received_at timestamptz NOT NULL DEFAULT now(),
  processed_at timestamptz,
  UNIQUE(provider_code,provider_event_id),
  CHECK(payload_encrypted IS NULL OR encryption_key_id IS NOT NULL)
);

CREATE TABLE withdrawals (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  party_id uuid NOT NULL REFERENCES parties(id),
  bank_account_id uuid NOT NULL REFERENCES party_bank_accounts(id),
  amount_cents bigint NOT NULL CHECK(amount_cents>0),
  currency_code char(3) NOT NULL DEFAULT 'USD' CHECK(currency_code='USD'),
  destination_snapshot_encrypted bytea NOT NULL,
  encryption_key_id text NOT NULL,
  destination_hash char(64) NOT NULL CHECK(destination_hash ~ '^[0-9a-f]{64}$'),
  fund_hold_id uuid NOT NULL UNIQUE REFERENCES fund_holds(id),
  status text NOT NULL DEFAULT 'pending' CHECK(status IN ('pending','approved','rejected','processing','paid','failed','review','cancelled')),
  requested_by uuid NOT NULL REFERENCES users(id),
  approval_reference uuid REFERENCES approval_requests(id) CHECK(approval_reference IS NULL),
  provider_code text,
  provider_payout_ref text,
  created_at timestamptz NOT NULL DEFAULT now(),
  version integer NOT NULL DEFAULT 1 CHECK(version>0),
  UNIQUE(provider_code,provider_payout_ref)
);
CREATE UNIQUE INDEX uq_party_ledger_kind ON ledger_accounts(party_id,kind) WHERE party_id IS NOT NULL;
CREATE UNIQUE INDEX uq_platform_ledger_kind ON ledger_accounts(kind) WHERE kind IN ('treasury','reserve','revenue');
CREATE INDEX ix_ledger_entries_account ON ledger_entries(account_id,transaction_id);
CREATE INDEX ix_ledger_txn_posted ON ledger_transactions(posted_at,id);
CREATE INDEX ix_holds_party ON fund_holds(party_id,status);
CREATE INDEX ix_recon_time ON ledger_reconciliations(kind,as_of);
CREATE INDEX ix_payment_request_party ON payment_requests(party_id,status,created_at);
CREATE UNIQUE INDEX uq_payment_credited_once ON payment_transactions(payment_request_id) WHERE status='credited';
CREATE INDEX ix_webhook_queue ON payment_webhook_events(status,received_at);
CREATE INDEX ix_withdrawals_queue ON withdrawals(status,created_at);
CREATE INDEX ix_withdrawals_party ON withdrawals(party_id,created_at);

-- Ledger account identity and journal history are immutable.
CREATE TRIGGER immutable_ledger_accounts BEFORE UPDATE OR DELETE ON ledger_accounts FOR EACH ROW EXECUTE FUNCTION common_reject_mutation();
CREATE TRIGGER immutable_ledger_entries BEFORE UPDATE OR DELETE ON ledger_entries FOR EACH ROW EXECUTE FUNCTION common_reject_mutation();
CREATE TRIGGER immutable_ledger_reconciliations BEFORE UPDATE OR DELETE ON ledger_reconciliations FOR EACH ROW EXECUTE FUNCTION common_reject_mutation();

CREATE FUNCTION ledger_guard_header() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF TG_OP='DELETE' THEN RAISE EXCEPTION 'ledger transaction immutable'; END IF;
 IF TG_OP='INSERT' THEN
   IF NEW.status<>'building' THEN RAISE EXCEPTION 'journal must start building'; END IF;
   RETURN NEW;
 END IF;
 IF OLD.status='building' AND NEW.status='posted' AND
    (to_jsonb(OLD)-'status'-'posted_at')=(to_jsonb(NEW)-'status'-'posted_at') THEN RETURN NEW; END IF;
 RAISE EXCEPTION 'ledger transaction immutable';
END $$;
CREATE TRIGGER ledger_guard_header BEFORE INSERT OR UPDATE OR DELETE ON ledger_transactions FOR EACH ROW EXECUTE FUNCTION ledger_guard_header();

CREATE FUNCTION ledger_guard_entry() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE st text;
BEGIN
 SELECT status INTO st FROM ledger_transactions WHERE id=NEW.transaction_id FOR UPDATE;
 IF st IS DISTINCT FROM 'building' THEN RAISE EXCEPTION 'cannot append to posted journal'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER ledger_guard_entry BEFORE INSERT ON ledger_entries FOR EACH ROW EXECUTE FUNCTION ledger_guard_entry();

-- Deferred checks are defense in depth, not a substitute for posting through ledger_post.
CREATE FUNCTION ledger_assert_posted() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE tid uuid; st text; n bigint; total numeric;
BEGIN
 IF TG_TABLE_NAME='ledger_transactions' THEN tid:=NEW.id; ELSE tid:=NEW.transaction_id; END IF;
 SELECT status INTO st FROM ledger_transactions WHERE id=tid;
 SELECT count(*),coalesce(sum(amount_cents),0) INTO n,total FROM ledger_entries WHERE transaction_id=tid;
 IF st IS DISTINCT FROM 'posted' OR n<2 OR total<>0 THEN RAISE EXCEPTION 'incomplete or unbalanced journal %',tid; END IF;
 RETURN NULL;
END $$;
CREATE CONSTRAINT TRIGGER ledger_header_balanced AFTER INSERT OR UPDATE ON ledger_transactions DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION ledger_assert_posted();
CREATE CONSTRAINT TRIGGER ledger_entry_balanced AFTER INSERT ON ledger_entries DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION ledger_assert_posted();

CREATE VIEW ledger_balances AS
 SELECT a.id AS account_id,a.code,a.kind,a.party_id,a.currency_code,
 coalesce(sum(e.amount_cents) FILTER (WHERE t.status='posted'),0)::numeric AS balance_cents
 FROM ledger_accounts a LEFT JOIN ledger_entries e ON e.account_id=a.id
 LEFT JOIN ledger_transactions t ON t.id=e.transaction_id GROUP BY a.id;

-- Trusted posting interface. Explicitly require READ COMMITTED so post-lock balance reads see committed writes.
-- Application must use one posting per transaction, or acquire the complete account lock set in sorted order first.
CREATE FUNCTION ledger_post(p_kind text,p_key text,p_lines jsonb,p_reference text DEFAULT NULL,p_memo text DEFAULT NULL,p_actor uuid DEFAULT NULL,p_reverses uuid DEFAULT NULL)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE tid uuid; existing public.ledger_transactions%ROWTYPE; canonical jsonb; payload jsonb; rec record; n int; total numeric; expected jsonb;
BEGIN
 IF current_setting('transaction_isolation') <> 'read committed' THEN RAISE EXCEPTION 'ledger posting requires READ COMMITTED'; END IF;
 IF p_key IS NULL OR length(p_key) NOT BETWEEN 1 AND 200 OR p_kind IS NULL OR btrim(p_kind)='' THEN RAISE EXCEPTION 'invalid posting identity'; END IF;
 IF jsonb_typeof(p_lines) IS DISTINCT FROM 'array' OR jsonb_array_length(p_lines)<2 OR jsonb_array_length(p_lines)>10000 THEN RAISE EXCEPTION 'invalid posting lines'; END IF;
 IF EXISTS(SELECT 1 FROM jsonb_array_elements(p_lines) j WHERE jsonb_typeof(j) IS DISTINCT FROM 'object' OR jsonb_typeof(j->'account_id') IS DISTINCT FROM 'string' OR jsonb_typeof(j->'amount_cents') IS DISTINCT FROM 'string' OR (j->>'amount_cents') !~ '^-?[0-9]+$') THEN RAISE EXCEPTION 'invalid posting line encoding'; END IF;
 SELECT jsonb_agg(jsonb_build_object('account_id',account_id,'amount_cents',amount_cents::text) ORDER BY account_id),count(*),sum(amount_cents)
 INTO canonical,n,total FROM (SELECT (j->>'account_id')::uuid account_id,sum((j->>'amount_cents')::bigint) amount_cents FROM jsonb_array_elements(p_lines) j GROUP BY 1 HAVING sum((j->>'amount_cents')::bigint)<>0) x;
 IF n<2 OR total<>0 THEN RAISE EXCEPTION 'journal must balance'; END IF;
 payload:=jsonb_build_object('kind',p_kind,'lines',canonical,'reference',p_reference,'memo',p_memo,'actor',p_actor,'reverses',p_reverses);
 -- Serialize identical idempotency keys before any account locks.
 PERFORM pg_advisory_xact_lock(hashtextextended(p_key,0));
 SELECT * INTO existing FROM public.ledger_transactions WHERE idempotency_key=p_key;
 IF FOUND THEN
   IF existing.request_payload IS DISTINCT FROM payload OR existing.status<>'posted' THEN RAISE EXCEPTION 'idempotency key conflict'; END IF;
   RETURN existing.id;
 END IF;
 IF p_reverses IS NOT NULL THEN
   IF NOT EXISTS(SELECT 1 FROM public.ledger_transactions WHERE id=p_reverses AND status='posted') THEN RAISE EXCEPTION 'reversal target not posted'; END IF;
   SELECT jsonb_agg(jsonb_build_object('account_id',account_id,'amount_cents',(-amount_cents)::text) ORDER BY account_id) INTO expected FROM public.ledger_entries WHERE transaction_id=p_reverses;
   IF canonical IS DISTINCT FROM expected THEN RAISE EXCEPTION 'reversal must exactly negate original'; END IF;
 END IF;
 -- Lock every affected account in deterministic UUID order, even external clearing.
 PERFORM a.id FROM public.ledger_accounts a JOIN jsonb_array_elements(canonical) j ON a.id=(j->>'account_id')::uuid ORDER BY a.id FOR UPDATE OF a;
 IF (SELECT count(*) FROM public.ledger_accounts a JOIN jsonb_array_elements(canonical) j ON a.id=(j->>'account_id')::uuid)<>n THEN RAISE EXCEPTION 'unknown ledger account'; END IF;
 FOR rec IN SELECT a.id,a.allow_negative,(j->>'amount_cents')::numeric delta FROM public.ledger_accounts a JOIN jsonb_array_elements(canonical) j ON a.id=(j->>'account_id')::uuid LOOP
   IF NOT rec.allow_negative AND (SELECT balance_cents FROM public.ledger_balances WHERE account_id=rec.id)+rec.delta<0 THEN RAISE EXCEPTION 'insufficient funds'; END IF;
 END LOOP;
 INSERT INTO public.ledger_transactions(kind,reference,idempotency_key,request_payload,memo,created_by,reverses_transaction_id) VALUES(p_kind,p_reference,p_key,payload,p_memo,p_actor,p_reverses) RETURNING id INTO tid;
 INSERT INTO public.ledger_entries(transaction_id,account_id,amount_cents) SELECT tid,(j->>'account_id')::uuid,(j->>'amount_cents')::bigint FROM jsonb_array_elements(canonical) j;
 UPDATE public.ledger_transactions SET status='posted',posted_at=clock_timestamp() WHERE id=tid;
 RETURN tid;
END $$;
REVOKE ALL ON FUNCTION ledger_post(text,text,jsonb,text,text,uuid,uuid) FROM PUBLIC;
-- Explicit service-role EXECUTE grant deferred until deployment privilege review.
REVOKE INSERT,UPDATE,DELETE,TRUNCATE ON ledger_accounts,ledger_transactions,ledger_entries FROM PUBLIC;

CREATE FUNCTION ledger_guard_hold() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE w public.ledger_accounts%ROWTYPE; h public.ledger_accounts%ROWTYPE;
BEGIN
 SELECT * INTO w FROM ledger_accounts WHERE id=NEW.wallet_account_id;
 SELECT * INTO h FROM ledger_accounts WHERE id=NEW.hold_account_id;
 IF w.kind IS DISTINCT FROM 'wallet' OR w.party_id IS DISTINCT FROM NEW.party_id OR h.party_id IS DISTINCT FROM NEW.party_id OR h.kind IS DISTINCT FROM NEW.hold_type||'_hold' THEN RAISE EXCEPTION 'hold account mismatch'; END IF;
 IF TG_OP='INSERT' THEN
   IF NEW.status<>'held' THEN RAISE EXCEPTION 'new hold must be held'; END IF;
   IF NOT EXISTS(SELECT 1 FROM ledger_transactions t JOIN ledger_entries e ON e.transaction_id=t.id WHERE t.id=NEW.hold_transaction_id AND t.status='posted' AND e.account_id=w.id AND e.amount_cents=-NEW.amount_cents) OR
      NOT EXISTS(SELECT 1 FROM ledger_entries WHERE transaction_id=NEW.hold_transaction_id AND account_id=h.id AND amount_cents=NEW.amount_cents) OR
      (SELECT count(*) FROM ledger_entries WHERE transaction_id=NEW.hold_transaction_id)<>2 THEN RAISE EXCEPTION 'hold journal mismatch'; END IF;
 ELSE
   IF OLD.status<>'held' OR NEW.status NOT IN ('released','consumed') OR (to_jsonb(OLD)-'status'-'resolution_transaction_id'-'resolved_at')<>(to_jsonb(NEW)-'status'-'resolution_transaction_id'-'resolved_at') THEN RAISE EXCEPTION 'invalid hold resolution'; END IF;
   IF NOT EXISTS(SELECT 1 FROM ledger_transactions t JOIN ledger_entries e ON e.transaction_id=t.id WHERE t.id=NEW.resolution_transaction_id AND t.status='posted' AND e.account_id=h.id AND e.amount_cents=-NEW.amount_cents) OR
      (SELECT count(*) FROM ledger_entries WHERE transaction_id=NEW.resolution_transaction_id)<>2 THEN RAISE EXCEPTION 'resolution journal mismatch'; END IF;
   IF NEW.status='released' AND NOT EXISTS(SELECT 1 FROM ledger_entries WHERE transaction_id=NEW.resolution_transaction_id AND account_id=w.id AND amount_cents=NEW.amount_cents) THEN RAISE EXCEPTION 'release must return to wallet'; END IF;
   IF NEW.status='consumed' AND (NEW.hold_type<>'withdrawal' OR NOT EXISTS(SELECT 1 FROM ledger_entries e JOIN ledger_accounts a ON a.id=e.account_id WHERE e.transaction_id=NEW.resolution_transaction_id AND a.kind='external' AND e.amount_cents=NEW.amount_cents)) THEN RAISE EXCEPTION 'invalid hold consumption'; END IF;
 END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER ledger_guard_hold BEFORE INSERT OR UPDATE ON fund_holds FOR EACH ROW EXECUTE FUNCTION ledger_guard_hold();
CREATE TRIGGER immutable_hold_delete BEFORE DELETE ON fund_holds FOR EACH ROW EXECUTE FUNCTION common_reject_mutation();

-- Payment and withdrawal records are scaffolding; live credit and payout are deliberately gated.
CREATE FUNCTION ledger_gate_payment() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF NEW.status='credited' THEN RAISE EXCEPTION 'payment credit adapter not enabled'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER gate_payment_request BEFORE INSERT OR UPDATE ON payment_requests FOR EACH ROW EXECUTE FUNCTION ledger_gate_payment();
CREATE TRIGGER gate_payment_transaction BEFORE INSERT OR UPDATE ON payment_transactions FOR EACH ROW EXECUTE FUNCTION ledger_gate_payment();

CREATE FUNCTION ledger_guard_withdrawal() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF NEW.status NOT IN ('pending','review') THEN RAISE EXCEPTION 'withdrawal decision/payout adapter not enabled'; END IF;
 IF TG_OP='UPDATE' AND (to_jsonb(OLD)-'status'-'version')<>(to_jsonb(NEW)-'status'-'version') THEN RAISE EXCEPTION 'withdrawal destination and amount immutable'; END IF;
 IF NOT EXISTS(SELECT 1 FROM fund_holds h WHERE h.id=NEW.fund_hold_id AND h.party_id=NEW.party_id AND h.hold_type='withdrawal' AND h.status='held' AND h.amount_cents=NEW.amount_cents) THEN RAISE EXCEPTION 'withdrawal hold mismatch'; END IF;
 IF NOT EXISTS(SELECT 1 FROM party_bank_accounts b WHERE b.id=NEW.bank_account_id AND b.party_id=NEW.party_id AND b.is_active AND b.verification_status='verified') THEN RAISE EXCEPTION 'withdrawal bank account not verified'; END IF;
 IF NOT EXISTS(SELECT 1 FROM parties p JOIN users u ON u.id=p.user_id WHERE p.id=NEW.party_id AND u.id=NEW.requested_by AND u.status='active') THEN RAISE EXCEPTION 'withdrawal requester mismatch'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER guard_withdrawal BEFORE INSERT OR UPDATE ON withdrawals FOR EACH ROW EXECUTE FUNCTION ledger_guard_withdrawal();
CREATE TRIGGER immutable_withdrawal_delete BEFORE DELETE ON withdrawals FOR EACH ROW EXECUTE FUNCTION common_reject_mutation();

COMMIT;
