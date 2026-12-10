BEGIN;
DO $$
DECLARE denied boolean:=false;
BEGIN
 IF treasury_funding_enabled() THEN RAISE EXCEPTION 'treasury gate must be closed'; END IF;
 IF NOT EXISTS(SELECT 1 FROM approval_workflows WHERE code='treasury_funding' AND status='draft') THEN RAISE EXCEPTION 'treasury draft missing'; END IF;
 BEGIN PERFORM execute_overdue_treasury(uuidv7(),uuidv7()); EXCEPTION WHEN raise_exception THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'treasury gate failed'; END IF;
END $$;
ROLLBACK;
