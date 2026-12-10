-- Disposable PostgreSQL 18 after migrations 001–006 and reference seeds.
BEGIN;
DO $$
DECLARE n int; denied boolean; u uuid; p uuid; l uuid; v uuid; sh uuid; sh2 uuid; st uuid; fr uuid; cat uuid; ec uuid; origin uuid; dest uuid; e uuid; sale uuid;
BEGIN
 SELECT count(*) INTO n FROM information_schema.tables WHERE table_schema='public' AND table_name IN ('funding_requests','contributions','contribution_refunds','shipment_expenses','expense_payments','shipment_sales','shipment_sale_receipts','sale_proceeds_utilizations','shipment_resolutions');
 IF n<>9 THEN RAISE EXCEPTION 'expected nine trade finance tables'; END IF;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('tf-'||uuidv7()||'@example.invalid','test','customer','active') RETURNING id INTO u;
 INSERT INTO parties(user_id,party_number,first_name,display_name,status,kyc_status) VALUES(u,left(uuidv7()::text,30),'Test','Test','active','pending') RETURNING id INTO p;
 SELECT id INTO fr FROM financial_rule_versions WHERE code='listing_settlement' AND revision=1;
 SELECT id INTO cat FROM product_categories WHERE code='food';
 SELECT id INTO ec FROM expense_categories WHERE code='goods';
 SELECT id INTO origin FROM countries WHERE iso2='IN';
 SELECT id INTO dest FROM countries WHERE iso2='AE';
 INSERT INTO listings(manager_party_id,listing_number,created_by) VALUES(p,uuidv7()::text,u) RETURNING id INTO l;
 INSERT INTO listing_versions(listing_id,revision,name,category_id,origin_country_id,destination_country_id,manager_capital_pct,investor_profit_pct,minimum_investment_cents,funding_target_cents,expected_sale_cents,cycle_days,financial_rule_version_id,terms_snapshot,created_by)
 VALUES(l,1,'Test',cat,origin,dest,20,60,100,200000,240000,5,fr,'{}',u) RETURNING id INTO v;
 UPDATE listings SET current_revision=1 WHERE id=l;
 INSERT INTO shipments(listing_version_id,shipment_number,name,expected_goods_cost_cents,expected_sale_cents) VALUES(v,1,'First',100000,120000) RETURNING id INTO sh;
 INSERT INTO shipments(listing_version_id,shipment_number,name,expected_goods_cost_cents,expected_sale_cents) VALUES(v,2,'Second',100000,120000) RETURNING id INTO sh2;
 INSERT INTO shipment_steps(shipment_id,sequence_no,name,owner_kind,planned_duration_days) VALUES(sh2,1,'Test step','operations',1) RETURNING id INTO st;
 INSERT INTO shipment_expenses(shipment_id,category_id,expense_kind,description,planned_amount_cents,created_by) VALUES(sh,ec,'goods','Goods',100000,u) RETURNING id INTO e;
 IF (SELECT planned_expense_cents FROM shipment_finance_summary WHERE shipment_id=sh)<>100000 THEN RAISE EXCEPTION 'planned total mismatch'; END IF;
 denied:=false;
 BEGIN INSERT INTO shipment_expenses(shipment_id,step_id,category_id,expense_kind,description,created_by) VALUES(sh,st,ec,'step','Cross shipment',u); EXCEPTION WHEN raise_exception THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'cross shipment expense accepted'; END IF;
 denied:=false;
 BEGIN UPDATE shipment_expenses SET status='approved' WHERE id=e; EXCEPTION WHEN raise_exception THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'expense execution gate bypassed'; END IF;
 INSERT INTO shipment_sales(shipment_id,sale_kind,buyer_name,buyer_country_id,amount_cents,created_by) VALUES(sh,'original','Buyer',dest,120000,u) RETURNING id INTO sale;
 denied:=false;
 BEGIN INSERT INTO shipment_resolutions(shipment_id,resolution_type,reason,replacement_sale_id,requested_by) VALUES(sh,'resale','Test',sale,u); EXCEPTION WHEN raise_exception THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'original sale accepted as resale'; END IF;
 denied:=false;
 BEGIN INSERT INTO funding_requests(listing_id,listing_version_id,request_type,amount_cents,reason,requested_by,status) VALUES(l,v,'overrun_fill',1000,'Test',u,'approved'); EXCEPTION WHEN raise_exception THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'funding approval gate bypassed'; END IF;
 IF (SELECT raised_cents FROM listing_capital_summary WHERE listing_id=l)<>0 THEN RAISE EXCEPTION 'unexpected capital'; END IF;
END $$;
ROLLBACK;
