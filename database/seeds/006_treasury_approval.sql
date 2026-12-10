BEGIN;
INSERT INTO permissions(code,name,module) VALUES('treasury.manage','Treasury funding','finance') ON CONFLICT(code) DO NOTHING;
INSERT INTO role_permissions(role_id,permission_id) SELECT r.id,p.id FROM roles r CROSS JOIN permissions p WHERE r.code IN ('owner','finance') AND p.code='treasury.manage' ON CONFLICT(role_id,permission_id) DO NOTHING;
INSERT INTO approval_workflows(code,revision,name,subject_type) VALUES('treasury_funding',1,'Treasury funding','treasury_funding') ON CONFLICT(code,revision) DO NOTHING;
INSERT INTO approval_workflow_steps(workflow_id,sequence_no,name,required_role_id,required_permission_id,required_approvals,maker_checker,allow_owner_override)
SELECT w.id,1,'Independent finance decision',r.id,p.id,1,true,true FROM approval_workflows w CROSS JOIN roles r CROSS JOIN permissions p WHERE w.code='treasury_funding' AND w.revision=1 AND w.status='draft' AND r.code='finance' AND p.code='treasury.manage' ON CONFLICT(workflow_id,sequence_no) DO NOTHING;
COMMIT;
