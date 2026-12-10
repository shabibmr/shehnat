BEGIN;
SET LOCAL search_path=public,pg_catalog;
-- Draft-only templates, no production activation implied.
INSERT INTO approval_workflows(code,revision,name,subject_type)
SELECT x,1,replace(x,'_',' '),x FROM unnest(ARRAY['identity_kyc','investor_registration','manager_registration','kyc_renewal']) AS x
ON CONFLICT(code,revision) DO NOTHING;
INSERT INTO approval_workflow_steps(workflow_id,sequence_no,name,required_role_id,required_permission_id,required_approvals,maker_checker,allow_owner_override)
SELECT w.id,1,'Reviewer decision',r.id,p.id,1,true,true FROM approval_workflows w CROSS JOIN roles r CROSS JOIN permissions p
WHERE w.revision=1 AND w.status='draft' AND w.code IN ('identity_kyc','investor_registration','manager_registration','kyc_renewal') AND r.code='reviewer' AND p.code='application.approve'
AND NOT EXISTS(SELECT 1 FROM approval_workflow_steps s WHERE s.workflow_id=w.id AND s.sequence_no=1)
ON CONFLICT(workflow_id,sequence_no) DO NOTHING;
COMMIT;
