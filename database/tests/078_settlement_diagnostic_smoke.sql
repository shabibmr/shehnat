BEGIN;
DO $$ BEGIN
 IF has_function_privilege('shehnat_api_trade','public.capture_settlement_diagnostic(uuid,uuid,integer)','EXECUTE') OR has_table_privilege('shehnat_api_trade','public.settlement_diagnostic_revisions','INSERT,UPDATE,DELETE,SELECT') THEN RAISE EXCEPTION 'diagnostic exposed to API'; END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_trigger WHERE tgrelid='public.settlement_diagnostic_revisions'::regclass AND tgname='immutable_settlement_diagnostic' AND NOT tgisinternal) THEN RAISE EXCEPTION 'immutable guard missing'; END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_trigger WHERE tgrelid='public.settlements'::regclass AND tgname='guard_settlement' AND NOT tgisinternal) THEN RAISE EXCEPTION 'draft-only guard removed'; END IF;
END $$;
ROLLBACK;
