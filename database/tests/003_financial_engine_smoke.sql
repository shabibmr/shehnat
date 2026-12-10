-- Run as migration owner on disposable PostgreSQL 18 after migrations/seeds 001-003.
BEGIN;
DO $$
DECLARE treasury uuid; reserve uuid; ext uuid; tx uuid; replay uuid; reversal uuid; k text:=uuidv7()::text; lines jsonb; failed boolean; n int;
BEGIN
 SELECT count(*) INTO n FROM information_schema.tables WHERE table_schema='public' AND table_name IN ('ledger_accounts','ledger_transactions','ledger_entries','fund_holds','ledger_reconciliations','payment_requests','payment_transactions','payment_webhook_events','withdrawals');
 IF n<>9 THEN RAISE EXCEPTION 'expected nine financial tables'; END IF;
 SELECT id INTO treasury FROM ledger_accounts WHERE code='platform:treasury';
 SELECT id INTO reserve FROM ledger_accounts WHERE code='platform:reserve';
 SELECT id INTO ext FROM ledger_accounts WHERE code='external:clearing';
 lines:=jsonb_build_array(jsonb_build_object('account_id',ext,'amount_cents','-1000'),jsonb_build_object('account_id',treasury,'amount_cents','1000'));
 tx:=ledger_post('test',k,lines);
 replay:=ledger_post('test',k,lines);
 IF tx<>replay THEN RAISE EXCEPTION 'replay duplicate'; END IF;
 IF (SELECT balance_cents FROM ledger_balances WHERE account_id=treasury)<>1000 THEN RAISE EXCEPTION 'balance incorrect'; END IF;
 failed:=false;
 BEGIN PERFORM ledger_post('different',k,lines); EXCEPTION WHEN raise_exception THEN failed:=true; END;
 IF NOT failed THEN RAISE EXCEPTION 'conflicting key accepted'; END IF;
 failed:=false;
 BEGIN PERFORM ledger_post('test',k||':over',jsonb_build_array(jsonb_build_object('account_id',treasury,'amount_cents','-1001'),jsonb_build_object('account_id',reserve,'amount_cents','1001'))); EXCEPTION WHEN raise_exception THEN failed:=true; END;
 IF NOT failed THEN RAISE EXCEPTION 'overspend accepted'; END IF;
 failed:=false;
 BEGIN PERFORM ledger_post('test',k||':bad',jsonb_build_array(jsonb_build_object('account_id',treasury,'amount_cents','-1'),jsonb_build_object('account_id',reserve,'amount_cents','2'))); EXCEPTION WHEN raise_exception THEN failed:=true; END;
 IF NOT failed THEN RAISE EXCEPTION 'unbalanced journal accepted'; END IF;
 reversal:=ledger_post('reversal',k||':reverse',jsonb_build_array(jsonb_build_object('account_id',ext,'amount_cents','1000'),jsonb_build_object('account_id',treasury,'amount_cents','-1000')),NULL,NULL,NULL,tx);
 IF (SELECT balance_cents FROM ledger_balances WHERE account_id=treasury)<>0 THEN RAISE EXCEPTION 'reversal failed'; END IF;
 failed:=false;
 BEGIN UPDATE ledger_entries SET amount_cents=1 WHERE transaction_id=tx; EXCEPTION WHEN raise_exception THEN failed:=true; END;
 IF NOT failed THEN RAISE EXCEPTION 'journal entry mutable'; END IF;
END $$;
SET CONSTRAINTS ALL IMMEDIATE;
ROLLBACK;
