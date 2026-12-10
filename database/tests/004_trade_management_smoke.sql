-- Disposable PostgreSQL 18, after migrations and seeds 001–004.
BEGIN;
DO $$
DECLARE n int; u uuid; p uuid; l uuid; v uuid; sh uuid; fr uuid; cat uuid; origin uuid; dest uuid; rejected boolean;
BEGIN
 SELECT count(*) INTO n FROM information_schema.tables WHERE table_schema='public' AND table_name IN ('listings','listing_versions','listing_parties','listing_status_history','listing_deposit_waivers','listing_market_assessments','shipments','shipment_items','shipment_stages','shipment_stage_history','step_templates','step_template_items','shipment_steps','shipment_step_requirements','shipment_plan_changes');
 IF n<>15 THEN RAISE EXCEPTION 'expected 15 trade tables'; END IF;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('trade-'||uuidv7()||'@example.invalid','test','customer','active') RETURNING id INTO u;
 INSERT INTO parties(user_id,party_number,first_name,display_name,status,kyc_status) VALUES(u,left(uuidv7()::text,30),'Test','Test','active','pending') RETURNING id INTO p;
 SELECT id INTO fr FROM financial_rule_versions WHERE code='listing_settlement' AND revision=1;
 SELECT id INTO cat FROM product_categories WHERE code='food';
 SELECT id INTO origin FROM countries WHERE iso2='IN';
 SELECT id INTO dest FROM countries WHERE iso2='AE';
 INSERT INTO listings(manager_party_id,listing_number,created_by) VALUES(p,uuidv7()::text,u) RETURNING id INTO l;
 INSERT INTO listing_versions(listing_id,revision,name,category_id,origin_country_id,destination_country_id,manager_capital_pct,investor_profit_pct,minimum_investment_cents,funding_target_cents,expected_sale_cents,cycle_days,financial_rule_version_id,terms_snapshot,created_by)
 VALUES(l,1,'Test',cat,origin,dest,20,60,100,100000,120000,5,fr,'{}',u) RETURNING id INTO v;
 UPDATE listings SET current_revision=1 WHERE id=l;
 INSERT INTO listing_parties(listing_version_id,role_code,party_id) VALUES(v,'manager',p);
 INSERT INTO shipments(listing_version_id,shipment_number,name,expected_goods_cost_cents,expected_sale_cents) VALUES(v,1,'Test shipment',100000,120000) RETURNING id INTO sh;
 INSERT INTO shipment_steps(shipment_id,sequence_no,name,owner_kind,planned_duration_days,stage_id) SELECT sh,stage_no,name,'operations',1,id FROM shipment_stages WHERE stage_no BETWEEN 1 AND 5;
 IF (SELECT calculated_target_cents FROM listing_plan_totals WHERE listing_version_id=v)<>100000 THEN RAISE EXCEPTION 'target calculation mismatch'; END IF;
 UPDATE listings SET status='in_review' WHERE id=l;
 IF (SELECT derived_stage FROM shipment_progress WHERE shipment_id=sh)<>0 THEN RAISE EXCEPTION 'unexpected stage'; END IF;
 rejected:=false;
 BEGIN UPDATE shipment_steps SET name='change' WHERE shipment_id=sh; EXCEPTION WHEN raise_exception THEN rejected:=true; END;
 IF NOT rejected THEN RAISE EXCEPTION 'submitted plan mutable'; END IF;
 rejected:=false;
 BEGIN UPDATE listings SET status='live',approved_version_id=v WHERE id=l; EXCEPTION WHEN raise_exception THEN rejected:=true; END;
 IF NOT rejected THEN RAISE EXCEPTION 'live activation allowed'; END IF;
 INSERT INTO ledger_accounts(code,kind,listing_id) VALUES('escrow:'||l,'escrow',l);
 rejected:=false;
 BEGIN INSERT INTO ledger_accounts(code,kind,listing_id) VALUES('duplicate:'||l,'escrow',l); EXCEPTION WHEN unique_violation THEN rejected:=true; END;
 IF NOT rejected THEN RAISE EXCEPTION 'duplicate escrow'; END IF;
END $$;
ROLLBACK;
