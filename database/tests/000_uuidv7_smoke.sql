BEGIN;
SET LOCAL search_path = public, pg_catalog;
DO $test$
DECLARE
  v uuid;
  h text;
  ms bigint;
  lo bigint;
  hi bigint;
  distinct_count integer;
BEGIN
  lo := floor(extract(epoch FROM clock_timestamp()) * 1000)::bigint;
  v := uuidv7();
  hi := floor(extract(epoch FROM clock_timestamp()) * 1000)::bigint;
  h := replace(v::text, '-', '');
  ms := ('x' || substr(h, 1, 12))::bit(48)::bigint;
  IF substr(h, 13, 1) <> '7' OR substr(h, 17, 1) NOT IN ('8','9','a','b') THEN
    RAISE EXCEPTION 'invalid UUIDv7 version or variant: %', v;
  END IF;
  IF ms NOT BETWEEN lo AND hi THEN
    RAISE EXCEPTION 'invalid UUIDv7 timestamp: %', v;
  END IF;
  SELECT count(DISTINCT uuidv7()) INTO distinct_count FROM generate_series(1, 10000);
  IF distinct_count <> 10000 THEN
    RAISE EXCEPTION 'UUIDv7 uniqueness smoke failed';
  END IF;
END
$test$;
ROLLBACK;
