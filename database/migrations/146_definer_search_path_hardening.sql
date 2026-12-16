BEGIN;
-- Put pg_temp last on every function that sets a search_path without it, so a
-- caller's temporary types cannot shadow built-in ones inside owner-run code.
DO $$
DECLARE f record;
BEGIN
 FOR f IN SELECT p.oid::regprocedure AS signature, substr(c,length('search_path=')+1) AS path
  FROM pg_proc p CROSS JOIN unnest(p.proconfig) c
  WHERE p.pronamespace='public'::regnamespace AND c LIKE 'search_path=%' AND c !~ ', pg_temp$'
 LOOP EXECUTE format('ALTER FUNCTION %s SET search_path = %s, pg_temp',f.signature,f.path); END LOOP;
END $$;
COMMIT;
