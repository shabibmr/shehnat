-- A search_path without pg_temp last looks in the caller's temporary schema
-- first for type names. Inside SECURITY DEFINER that runs caller code as the
-- owner, including through helpers that set their own search_path.
DO $$
DECLARE unsafe text;
BEGIN
 SELECT string_agg(p.oid::regprocedure::text,', ') INTO unsafe FROM pg_proc p
 WHERE p.pronamespace='public'::regnamespace
   AND (p.prosecdef OR EXISTS(SELECT 1 FROM unnest(p.proconfig) c WHERE c LIKE 'search_path=%'))
   AND NOT EXISTS(SELECT 1 FROM unnest(p.proconfig) c WHERE c ~ '^search_path=.*, pg_temp$');
 IF unsafe IS NOT NULL THEN RAISE EXCEPTION 'function search_path must end with pg_temp: %',unsafe; END IF;
END $$;
