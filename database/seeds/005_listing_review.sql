BEGIN;
INSERT INTO approval_workflows(code,revision,name,subject_type) VALUES('listing_review',1,'Listing review','listing_review') ON CONFLICT(code,revision) DO NOTHING;
INSERT INTO approval_workflow_steps(workflow_id,sequence_no,name,required_role_id,required_permission_id,required_approvals,maker_checker,allow_owner_override)
SELECT w.id,1,'Listing reviewer decision',r.id,p.id,1,true,true FROM approval_workflows w CROSS JOIN roles r CROSS JOIN permissions p WHERE w.code='listing_review' AND w.revision=1 AND w.status='draft' AND r.code='reviewer' AND p.code='application.approve' ON CONFLICT(workflow_id,sequence_no) DO NOTHING;
COMMIT;
