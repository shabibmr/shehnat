# Typed approval and document references
Status: proposed implementation detail (2026-12-10)
Use actual FK to immutable application version for common approval and document evidence. Future migration extends typed columns and exactly-one constraints instead of arbitrary table-name/UUID. Approval engine controls decisions; domain service applies business effect atomically. Workflow, evidence and actions pinned; no unchecked polymorphic financial reference. Trade subjects are deferred until their tables exist. See ../production/common-services/APPROVAL_ENGINE.md.
