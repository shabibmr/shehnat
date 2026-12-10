BEGIN;
SET LOCAL search_path = public, pg_catalog;
INSERT INTO roles(code,name,is_system) VALUES ('customer','customer',true),('owner','owner',true),('reviewer','reviewer',true),('operations','operations',true),('finance','finance',true) ON CONFLICT(code) DO NOTHING;
INSERT INTO permissions(code,name,module) VALUES ('profile.own','profile.own','profile'),('application.submit','application.submit','application'),('application.review','application.review','application'),('application.approve','application.approve','application'),('settings.manage','settings.manage','settings'),('category.manage','category.manage','category'),('staff.manage','staff.manage','staff'),('shareholder.manage','shareholder.manage','shareholder'),('bank.verify','bank.verify','bank'),('audit.read','audit.read','audit'),('listing.create','listing.create','listing'),('investment.create','investment.create','investment') ON CONFLICT(code) DO NOTHING;
INSERT INTO role_permissions(role_id,permission_id) SELECT r.id,p.id FROM roles r CROSS JOIN permissions p WHERE r.code='owner' AND p.code NOT IN ('profile.own','application.submit','listing.create','investment.create') OR r.code='customer' AND p.code IN ('profile.own','application.submit','listing.create','investment.create') OR r.code='reviewer' AND p.code IN ('application.review','application.approve') OR r.code='finance' AND p.code='bank.verify' ON CONFLICT(role_id,permission_id) DO NOTHING;
INSERT INTO product_categories(code,name) VALUES ('food','Food'),('building','Building Materials'),('textiles','Textiles'),('energy','Energy'),('other','Other') ON CONFLICT(code) DO NOTHING;
INSERT INTO expense_categories(code,name) VALUES ('goods','goods'),('transport','transport'),('freight','freight'),('insurance','insurance'),('customs','customs'),('clearance','clearance'),('storage','storage'),('demurrage','demurrage'),('inspection','inspection'),('other','other') ON CONFLICT(code) DO NOTHING;
INSERT INTO system_settings(key,value,value_type,category,is_editable) VALUES
('funding.overdue_days','5','number','funding',true),
('listing.deposit_timeout_days','14','number','listing',true),
('listing.terms_timeout_days','14','number','listing',true),
('investor.minimum_age','18','number','compliance',true),
('document.max_size_bytes','5242880','number','document',true),
('platform.base_currency','"USD"','string','finance',false)
ON CONFLICT(key) DO NOTHING;
INSERT INTO financial_rule_versions(code,revision,name,parameters,calculation_version,status) VALUES ('listing_settlement',1,'Draft only','{}','unapproved','draft') ON CONFLICT(code,revision) DO NOTHING;
-- SAMPLE ONLY: replace/extend with validated full ISO dataset before launch. No blocked countries seeded.
INSERT INTO countries(iso2,iso3,name,phone_code) VALUES ('AE','ARE','United Arab Emirates','+971'),('IN','IND','India','+91'),('US','USA','United States','+1'),('GB','GBR','United Kingdom','+44') ON CONFLICT(iso2) DO NOTHING;
COMMIT;
