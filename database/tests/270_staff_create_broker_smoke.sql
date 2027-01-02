BEGIN;
SET LOCAL search_path=public,pg_catalog;
CREATE FUNCTION pg_temp.up(p_actor uuid,p_party uuid,p_type text) RETURNS uuid LANGUAGE sql AS $$
 SELECT (public.staff_upload_broker_document(p_actor,p_party,p_type,p_type||'.pdf','application/pdf',100,encode(sha256(uuidv7()::text::bytea),'hex'),'smoke/'||uuidv7(),'test')->>'documentVersionId')::uuid $$;
CREATE FUNCTION pg_temp.send(p_actor uuid,p_party uuid,p_version integer,p_trader text,p_country uuid,p_trading uuid,p_licence uuid,p_agreement uuid) RETURNS uuid LANGUAGE sql AS $$
 SELECT (public.staff_submit_broker_registration(p_actor,p_party,p_version,p_trader,p_country,p_trading,p_licence,p_agreement,decode(repeat('ab',40),'hex'),'test',encode(sha256(decode(repeat('ab',40),'hex')),'hex'))->>'approvalRequestId')::uuid $$;
DO $$
DECLARE own uuid; maker uuid; loader uuid; checker uuid; fin uuid; p uuid; u uuid; other uuid; x jsonb; country uuid; trading uuid; licence uuid; deed uuid; foreign_deed uuid; req uuid; v integer; n integer; profile jsonb;
BEGIN
 SELECT id INTO country FROM countries WHERE iso2='IN';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','t','staff','active') RETURNING id INTO own;
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','t','staff','active') RETURNING id INTO maker;
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','t','staff','active') RETURNING id INTO loader;
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','t','staff','active') RETURNING id INTO checker;
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','t','staff','active') RETURNING id INTO fin;
 INSERT INTO user_roles(user_id,role_id) SELECT own,id FROM roles WHERE code='owner' UNION ALL SELECT x1.id,r.id FROM (VALUES(maker),(loader),(checker)) x1(id),roles r WHERE r.code='reviewer' UNION ALL SELECT fin,id FROM roles WHERE code='finance';
 UPDATE approval_workflows SET status='published',published_at=now() WHERE code='manager_registration' AND status='draft' AND NOT EXISTS(SELECT 1 FROM approval_workflows WHERE code='manager_registration' AND status='published');

 -- Create: permission, duplicate, and nothing is approved by creating.
 BEGIN PERFORM staff_create_broker(fin,'broker_270@example.invalid','A','A'); RAISE EXCEPTION 'finance created'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 p:=(staff_create_broker(maker,'broker_270@example.invalid','Amina','Amina Trading')->>'partyId')::uuid;
 BEGIN PERFORM staff_create_broker(maker,'broker_270@example.invalid','A','A'); RAISE EXCEPTION 'duplicate'; EXCEPTION WHEN unique_violation THEN IF SQLERRM<>'email_in_use' THEN RAISE; END IF; END;
 BEGIN PERFORM staff_start_broker_registration(maker,p); RAISE EXCEPTION 'second registration'; EXCEPTION WHEN unique_violation THEN IF SQLERRM<>'registration_exists' THEN RAISE; END IF; END;
 SELECT user_id INTO u FROM parties WHERE id=p;
 IF EXISTS(SELECT 1 FROM party_roles WHERE party_id=p AND role_code='manager' AND status='active') OR NOT EXISTS(SELECT 1 FROM users WHERE id=u AND status='pending_verification') THEN RAISE EXCEPTION 'created as active'; END IF;
 -- An existing customer.
 other:=(staff_create_investor(maker,'existing_270@example.invalid','B','B')->>'partyId')::uuid;
 PERFORM staff_start_broker_registration(maker,other);
 x:=staff_broker_registrations(maker,NULL,1);
 -- Two made in the same millisecond may come in either order.
 IF NOT (x->>'hasMore')::boolean OR ARRAY[x->'items'->0->>'partyId',staff_broker_registrations(maker,(x->>'nextCursor')::uuid,1)->'items'->0->>'partyId'] NOT IN (ARRAY[p::text,other::text],ARRAY[other::text,p::text]) THEN RAISE EXCEPTION 'list %',x; END IF;

 -- Documents, before the identity check is approved.
 BEGIN PERFORM pg_temp.up(fin,p,'trading_profile'); RAISE EXCEPTION 'finance uploaded'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM pg_temp.up(loader,p,'photo_id'); RAISE EXCEPTION 'wrong type'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 trading:=pg_temp.up(loader,p,'trading_profile'); licence:=pg_temp.up(loader,p,'trade_licence'); deed:=pg_temp.up(loader,p,'broker_agreement'); foreign_deed:=pg_temp.up(loader,other,'broker_agreement');
 x:=staff_read_broker_registration(maker,p); v:=(x->>'version')::integer;
 IF x->>'status'<>'draft' OR jsonb_array_length(x->'documents')<>3 OR x->'submitted'<>'null'::jsonb THEN RAISE EXCEPTION 'read %',x; END IF;

 -- Submit: identity first, then the right documents for the trader type.
 BEGIN PERFORM pg_temp.send(maker,p,v,'business',country,trading,licence,deed); RAISE EXCEPTION 'no identity check'; EXCEPTION WHEN check_violation THEN IF SQLERRM<>'manager_not_eligible' THEN RAISE; END IF; END;
 PERFORM iam_register_customer('https://smoke/','sub-270','broker_270@example.invalid','Amina','Amina Trading');
 UPDATE parties SET last_name='K',date_of_birth='1990-01-01',nationality_id=country,residence_country_id=country,kyc_status='approved',kyc_verified_at=now() WHERE id=p;
 BEGIN PERFORM pg_temp.send(fin,p,v,'business',country,trading,licence,deed); RAISE EXCEPTION 'finance submitted'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM pg_temp.send(maker,p,v,'business',country,trading,NULL,deed); RAISE EXCEPTION 'business without licence'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM pg_temp.send(maker,p,v,'individual',country,trading,NULL,NULL); RAISE EXCEPTION 'no agreement'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM pg_temp.send(maker,p,v,'individual',country,trading,NULL,foreign_deed); RAISE EXCEPTION 'agreement of another broker'; EXCEPTION WHEN check_violation THEN IF SQLERRM<>'broker_documents_required' THEN RAISE; END IF; END;
 BEGIN PERFORM pg_temp.send(maker,p,v,'individual',country,trading,NULL,licence); RAISE EXCEPTION 'licence as agreement'; EXCEPTION WHEN check_violation THEN IF SQLERRM<>'broker_documents_required' THEN RAISE; END IF; END;
 BEGIN PERFORM pg_temp.send(maker,p,v+1,'business',country,trading,licence,deed); RAISE EXCEPTION 'stale'; EXCEPTION WHEN serialization_failure THEN NULL; END;
 req:=pg_temp.send(maker,p,v,'business',country,trading,licence,deed);
 SELECT count(*) INTO n FROM document_links l JOIN application_versions av ON av.id=l.application_version_id JOIN applications a ON a.id=av.application_id WHERE a.party_id=p AND a.application_type='manager_registration'; IF n<>3 THEN RAISE EXCEPTION 'links %',n; END IF;
 IF NOT EXISTS(SELECT 1 FROM audit_logs WHERE actor_id=maker AND action='manager.submit' AND details->>'byStaff'='true') THEN RAISE EXCEPTION 'not audited as staff'; END IF;
 BEGIN PERFORM pg_temp.up(loader,p,'trade_licence'); RAISE EXCEPTION 'upload during review'; EXCEPTION WHEN check_violation THEN NULL; END;
 IF EXISTS(SELECT 1 FROM jsonb_array_elements(staff_broker_registrations(maker,NULL,100)->'items') i WHERE i->>'partyId'=p::text) THEN RAISE EXCEPTION 'submitted one still listed'; END IF;

 -- Independent review: neither the submitter nor the uploader, the owner included.
 IF iam_reviewer_eligible(maker,req) OR iam_reviewer_eligible(loader,req) OR NOT iam_reviewer_eligible(checker,req) THEN RAISE EXCEPTION 'eligibility'; END IF;
 BEGIN PERFORM manager_decide_registration(maker,req,1,'return','x',NULL,NULL,NULL); RAISE EXCEPTION 'maker decided'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 x:=staff_application_review(own,req,'manager_registration','detail');
 IF jsonb_array_length(x->'documents')<>3 THEN RAISE EXCEPTION 'reviewer documents %',x->'documents'; END IF;
 PERFORM staff_application_review(own,req,'manager_registration','download',licence,'t'),staff_application_review(own,req,'manager_registration','download',deed,'t');

 -- Returned: the last submission can be corrected and sent again, then approved.
 PERFORM manager_decide_registration(own,req,1,'return','Licence unreadable',NULL,NULL,NULL);
 x:=staff_read_broker_registration(maker,p);
 IF x->>'status'<>'returned' OR x->>'decisionReason'<>'Licence unreadable' OR x->'submitted'->>'data'<>repeat('ab',40) THEN RAISE EXCEPTION 'returned %',x; END IF;
 req:=pg_temp.send(maker,p,(x->>'version')::integer,'business',country,trading,pg_temp.up(loader,p,'trade_licence'),deed);
 profile:=jsonb_build_object('tradingName','Amina Trading','activities','Rice','registrationNumber','R-1','yearsOfExperience',3,'previousShipmentCount',4,'acknowledged',true,'registrationCountryId',country,'documentVersionId',trading);
 PERFORM manager_decide_registration(own,req,1,'approve','Checked',profile,10000000,true);
 IF NOT EXISTS(SELECT 1 FROM party_roles WHERE party_id=p AND role_code='manager' AND status='active') THEN RAISE EXCEPTION 'not active'; END IF;
 BEGIN PERFORM staff_start_broker_registration(maker,p); RAISE EXCEPTION 'registered twice'; EXCEPTION WHEN check_violation OR unique_violation THEN NULL; END;
 RAISE NOTICE 'SMOKE270 OK';
END $$;
ROLLBACK;
