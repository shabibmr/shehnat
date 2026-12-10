BEGIN;
SET LOCAL search_path=public,pg_catalog;
-- Preserve original migrations. This forward migration adds defense in depth.
CREATE FUNCTION ledger_assert_protected_balances() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE a record;
BEGIN
 FOR a IN SELECT DISTINCT la.id FROM ledger_entries e JOIN ledger_accounts la ON la.id=e.account_id WHERE e.transaction_id=NEW.id AND NOT la.allow_negative ORDER BY la.id LOOP
   PERFORM id FROM ledger_accounts WHERE id=a.id FOR UPDATE;
   IF (SELECT balance_cents FROM ledger_balances WHERE account_id=a.id)<0 THEN RAISE EXCEPTION 'protected account negative'; END IF;
 END LOOP;
 RETURN NULL;
END $$;
CREATE CONSTRAINT TRIGGER ledger_protected_balance_check AFTER INSERT OR UPDATE ON ledger_transactions DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION ledger_assert_protected_balances();
-- Do not treat this as a replacement for the posting function, grants, or READ COMMITTED.
CREATE FUNCTION common_guard_request_identity() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF (to_jsonb(NEW)-'assigned_to'-'status'-'current_step_id'-'decided_at'-'version') IS DISTINCT FROM (to_jsonb(OLD)-'assigned_to'-'status'-'current_step_id'-'decided_at'-'version') THEN RAISE EXCEPTION 'approval request identity immutable'; END IF;
 IF OLD.status<>'pending' THEN RAISE EXCEPTION 'terminal approval request immutable'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER guard_approval_request_identity BEFORE UPDATE ON approval_requests FOR EACH ROW EXECUTE FUNCTION common_guard_request_identity();
CREATE TRIGGER immutable_approval_request_delete BEFORE DELETE ON approval_requests FOR EACH ROW EXECUTE FUNCTION common_reject_mutation();
REVOKE CREATE ON SCHEMA public FROM PUBLIC;
COMMIT;
