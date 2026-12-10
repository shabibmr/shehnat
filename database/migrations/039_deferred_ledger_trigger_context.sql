BEGIN;
SET LOCAL search_path=public,pg_catalog;
-- Deferred triggers run at transaction commit, after the command's definer
-- context has returned. Retain all original journal checks and row locks.
-- Only the trigger functions, not the login, need elevated access.
ALTER FUNCTION public.ledger_assert_posted() SECURITY DEFINER;
ALTER FUNCTION public.ledger_assert_posted() SET search_path TO pg_catalog,public,pg_temp;
ALTER FUNCTION public.ledger_assert_protected_balances() SECURITY DEFINER;
ALTER FUNCTION public.ledger_assert_protected_balances() SET search_path TO pg_catalog,public,pg_temp;
REVOKE ALL ON FUNCTION public.ledger_assert_posted(),public.ledger_assert_protected_balances() FROM PUBLIC,shehnat_api_onboarding,shehnat_api_staff_review,shehnat_api_trade,shehnat_financial_read,shehnat_funding_commands;
COMMIT;
