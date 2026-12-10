BEGIN;
DO $$
DECLARE denied boolean:=false;
BEGIN
 IF internal_funding_enabled() THEN RAISE EXCEPTION 'financial gate must default closed'; END IF;
 BEGIN PERFORM fund_listing(uuidv7(),uuidv7(),'manager',100,'smoke'); EXCEPTION WHEN raise_exception THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'funding gate failed'; END IF;
END $$;
ROLLBACK;
