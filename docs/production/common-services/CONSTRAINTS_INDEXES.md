# Constraints and indexes
- `CREATE UNIQUE INDEX uq_approval_workflow_published ON approval_workflows(code) WHERE status='published'`
- `CREATE UNIQUE INDEX uq_approval_subject_request ON approval_requests(subject_id)`
- `CREATE UNIQUE INDEX uq_approval_vote ON approval_actions(request_id,step_id,actor_id) WHERE action='approve'`
- `CREATE INDEX ix_approval_queue ON approval_requests(status,assigned_to,requested_at)`
- `CREATE INDEX ix_approval_actions_request ON approval_actions(request_id,created_at)`
- `CREATE INDEX ix_approval_steps_role ON approval_workflow_steps(required_role_id)`
- `CREATE INDEX ix_documents_owner ON documents(owner_party_id,status)`
- `CREATE INDEX ix_document_links_application ON document_links(application_version_id)`
- `CREATE INDEX ix_document_access_version ON document_access_logs(document_version_id,created_at)`
- `CREATE INDEX ix_audit_entity ON audit_logs(entity_type,entity_id,created_at)`
- `CREATE INDEX ix_audit_actor ON audit_logs(actor_id,created_at)`
- `CREATE INDEX ix_notifications_queue ON notifications(status,available_at)`
- `CREATE INDEX ix_notifications_inbox ON notifications(recipient_user_id,created_at DESC)`
- `CREATE INDEX ix_comments_application ON comments(application_id,created_at)`
- `CREATE INDEX ix_comments_approval ON comments(approval_request_id,created_at)`
- `CREATE UNIQUE INDEX uq_legal_published ON legal_documents(code,locale) WHERE status='published'`
- `CREATE INDEX ix_consents_document ON user_consents(legal_document_id)`
- `CREATE INDEX ix_outbox_queue ON outbox_events(status,available_at)`
- `CREATE INDEX ix_outbox_aggregate ON outbox_events(aggregate_type,aggregate_id,created_at)`
## Integrity
Composite FKs pin subject type, workflow and steps. Unique vote per actor per step; request lock serializes actions; application lock serializes evidence links and review start. Workflow publication locks edits. Document owner/scan and freeze guarded. History mutation triggers protect append-only tables. Legal publication and consent version checks. Queues use status/available_at indexes and lease constraints.
## Remaining service enforcement
Actual actor must derive from verified token; never trust request body actor ID. Database grants must prevent direct writes to approval request status and append-only audit; trigger runs under caller by default, so implementation must use restricted transaction service or reviewed SECURITY DEFINER procedures with fixed search_path and grants. Do not grant untrusted clients direct DML. Domain checks, evidence completeness, chronological state changes, audit sanitization, retention, file verification and current consent requirements are not fully SQL-enforced. Workflow code/type mapping and publication review are service checks. Lock ordering and concurrency tests mandatory.
