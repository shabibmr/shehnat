BEGIN;
-- PostgreSQL 17 fallback only. Keep native PostgreSQL 18 UUIDv7 where available.
-- RFC 9562: 48-bit Unix millisecond timestamp, version 7, RFC variant,
-- 74 random bits derived from the core cryptographic UUIDv4 generator.
-- IDs are ordered by millisecond, not guaranteed monotonic within a millisecond.
DO $bootstrap$
BEGIN
  IF current_setting('server_version_num')::integer < 180000 THEN
    EXECUTE $ddl$
      CREATE FUNCTION public.uuidv7() RETURNS uuid
      LANGUAGE sql VOLATILE SECURITY INVOKER
      SET search_path = pg_catalog
      AS $function$
        SELECT (
          lpad(to_hex(floor(extract(epoch FROM clock_timestamp()) * 1000)::bigint), 12, '0')
          || '7' || substr(r, 14)
        )::uuid
        FROM (SELECT replace(gen_random_uuid()::text, '-', '') AS r) AS random_uuid
      $function$
    $ddl$;
  END IF;
END
$bootstrap$;
COMMIT;
