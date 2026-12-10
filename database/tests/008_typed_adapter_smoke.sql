BEGIN;
DO $$
DECLARE denied boolean:=false;
BEGIN
 BEGIN INSERT INTO approval_subjects(subject_type) VALUES('listing_review'); EXCEPTION WHEN check_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'untyped approval subject accepted'; END IF;
 denied:=false;
 BEGIN PERFORM trade_submit_draft(uuidv7(),uuidv7(),1); EXCEPTION WHEN raise_exception THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'missing listing accepted'; END IF;
END $$;
ROLLBACK;
