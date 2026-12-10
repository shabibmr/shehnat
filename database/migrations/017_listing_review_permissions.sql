BEGIN;
SET LOCAL search_path=public,pg_catalog;
INSERT INTO permissions(code,name,module) VALUES ('listing.review','Review listings','listing'),('listing.approve','Decide listing reviews','listing') ON CONFLICT(code) DO NOTHING;
-- Preserve currently eligible reviewer/owner roles; do not grant to other roles.
INSERT INTO role_permissions(role_id,permission_id)
SELECT r.id,p.id FROM roles r CROSS JOIN permissions p JOIN permissions old ON old.code=CASE p.code WHEN 'listing.review' THEN 'application.review' ELSE 'application.approve' END
JOIN role_permissions rp ON rp.permission_id=old.id
WHERE r.id=rp.role_id AND r.code IN ('owner','reviewer') AND p.code IN ('listing.review','listing.approve')
ON CONFLICT(role_id,permission_id) DO NOTHING;
-- Keep published workflow definitions immutable; add domain-specific eligibility to existing steps.
CREATE OR REPLACE FUNCTION common_can_review(actor uuid, step uuid) RETURNS boolean LANGUAGE sql STABLE AS $$
 SELECT EXISTS(SELECT 1 FROM approval_workflow_steps s JOIN approval_workflows w ON w.id=s.workflow_id JOIN users u ON u.id=actor
 JOIN user_roles ur ON ur.user_id=u.id JOIN roles r ON r.id=ur.role_id
 JOIN role_permissions rp ON rp.role_id=r.id
 WHERE s.id=step AND u.status='active' AND u.account_type='staff' AND ur.revoked_at IS NULL AND r.is_active
 AND rp.permission_id=s.required_permission_id AND (r.id=s.required_role_id OR (s.allow_owner_override AND r.code='owner'))
 AND (w.subject_type<>'listing_review' OR EXISTS(SELECT 1 FROM role_permissions lp JOIN permissions pm ON pm.id=lp.permission_id WHERE lp.role_id=r.id AND pm.code='listing.approve')))
$$;
COMMIT;
