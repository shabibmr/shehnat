# Entity relationships
```mermaid
erDiagram
 APPLICATION_VERSIONS ||--o| APPROVAL_SUBJECTS : referenced
 APPROVAL_SUBJECTS ||--o| APPROVAL_REQUESTS : reviewed
 APPROVAL_WORKFLOWS ||--o{ APPROVAL_WORKFLOW_STEPS : defines
 APPROVAL_WORKFLOWS ||--o{ APPROVAL_REQUESTS : pinned
 APPROVAL_REQUESTS ||--o{ APPROVAL_ACTIONS : records
 APPROVAL_WORKFLOW_STEPS ||--o{ APPROVAL_ACTIONS : votes
 USERS ||--o{ APPROVAL_ACTIONS : acts
 PARTIES ||--o{ DOCUMENTS : owns
 DOCUMENTS ||--o{ DOCUMENT_VERSIONS : versions
 DOCUMENT_VERSIONS ||--o{ DOCUMENT_LINKS : evidence
 APPLICATION_VERSIONS ||--o{ DOCUMENT_LINKS : includes
 DOCUMENT_VERSIONS ||--o{ DOCUMENT_ACCESS_LOGS : accessed
 USERS ||--o{ USER_CONSENTS : accepts
 LEGAL_DOCUMENTS ||--o{ USER_CONSENTS : version
 USERS ||--o{ NOTIFICATIONS : receives
 USERS ||--o{ IDEMPOTENCY_KEYS : scopes
 APPLICATIONS o|--o{ COMMENTS : context
 APPROVAL_REQUESTS o|--o{ COMMENTS : context
```
Audit and outbox entity IDs are informational correlation fields, not authoritative business foreign keys. Comments have exactly one typed context.
