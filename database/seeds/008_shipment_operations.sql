BEGIN;
INSERT INTO permissions(code,name,module) VALUES('shipment.operate','Shipment operations','shipment') ON CONFLICT(code) DO NOTHING;
INSERT INTO role_permissions(role_id,permission_id)
SELECT r.id,p.id FROM roles r CROSS JOIN permissions p WHERE r.code IN ('owner','operations') AND p.code='shipment.operate' ON CONFLICT(role_id,permission_id) DO NOTHING;
COMMIT;
