BEGIN;

-- The trusted API filters these reads by the authenticated investor's party.
-- Extend the existing trade role only for columns used by the read queries.
GRANT SELECT (id, listing_version_id, source, amount_cents, ledger_transaction_id, created_at)
  ON public.contributions TO shehnat_api_trade;
GRANT SELECT (contribution_id, amount_cents)
  ON public.contribution_refunds TO shehnat_api_trade;

COMMIT;
