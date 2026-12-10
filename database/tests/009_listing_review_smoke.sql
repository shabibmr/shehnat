BEGIN;
DO $$
DECLARE w uuid; denied boolean:=false;
BEGIN
 SELECT id INTO w FROM approval_workflows WHERE code='listing_review' AND revision=1 AND status='draft';
 IF w IS NULL THEN RAISE EXCEPTION 'listing review draft seed missing'; END IF;
 BEGIN INSERT INTO approval_subjects(subject_type) VALUES('listing_review'); EXCEPTION WHEN check_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'untyped listing subject accepted'; END IF;
END $$;
ROLLBACK;
