BEGIN;
INSERT INTO role_permissions(role_id,permission_id)
SELECT r.id,p.id FROM roles r CROSS JOIN permissions p WHERE r.code IN ('owner','reviewer') AND p.code IN ('listing.review','listing.approve') ON CONFLICT(role_id,permission_id) DO NOTHING;
COMMIT;
