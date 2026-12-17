BEGIN;
-- B01 R015: exclusive A05 SHS-09 reservation 230.
-- Protect only immutable Treasury contribution journals belonging to a
-- shareholder-approved listing or the explicit waiver_stand_in request.
-- No gate dependency, mutable workflow-state dependency, grant, or ledger
-- posting change. The deferred check acquires no business locks.
CREATE FUNCTION public.check_v11_shareholder_stand_in_reversal() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER
SET search_path=pg_catalog,public,pg_temp
AS $shareholder_reversal$
BEGIN
 IF NEW.status='posted'
    AND NEW.reverses_transaction_id IS NOT NULL
    AND EXISTS (
      SELECT 1
      FROM public.contributions c
      JOIN public.ledger_transactions source_journal
        ON source_journal.id=c.ledger_transaction_id
      WHERE c.ledger_transaction_id=NEW.reverses_transaction_id
        AND c.source='treasury'
        AND source_journal.kind='listing_treasury_funding'
        AND source_journal.reference=c.funding_request_id::text
        AND source_journal.created_by=c.created_by
        AND source_journal.reverses_transaction_id IS NULL
        AND (
          EXISTS (
            SELECT 1
            FROM public.funding_requests f
            WHERE f.id=c.funding_request_id
              AND f.listing_id=c.listing_id
              AND f.listing_version_id=c.listing_version_id
              AND f.request_type='waiver_stand_in'
          )
          OR EXISTS (
            SELECT 1
            FROM public.listing_shareholder_approvals a
            WHERE a.listing_version_id=c.listing_version_id
          )
        )
    )
 THEN
   RAISE EXCEPTION 'shareholder Treasury contribution reversal requires approved policy'
     USING ERRCODE='23514';
 END IF;
 RETURN NULL;
END
$shareholder_reversal$;

REVOKE ALL ON FUNCTION public.check_v11_shareholder_stand_in_reversal()
 FROM PUBLIC,shehnat_api_trade,shehnat_api_staff_review,shehnat_api_onboarding;

CREATE CONSTRAINT TRIGGER check_v11_shareholder_stand_in_reversal
 AFTER INSERT OR UPDATE ON public.ledger_transactions
 DEFERRABLE INITIALLY DEFERRED
 FOR EACH ROW
 EXECUTE FUNCTION public.check_v11_shareholder_stand_in_reversal();

COMMIT;
