# Common services API — draft contract
Base /api/v1; verified actor from auth, UUID strings, ISO timestamps, If-Match version for mutations; standard error envelope. No endpoint implemented.
| Method/path | Actor | Request / response |
|---|---|---|
| GET /staff/approvals | reviewer/owner | filters,status,assignedTo,cursor → authorized queue |
| GET /staff/approvals/{id} | eligible staff | → pinned workflow,step,revision,actions |
| POST /staff/approvals/{id}/actions | eligible staff | action,reason,assigneeId,expectedVersion → state,version |
| POST /staff/approval-workflows | owner | code,subjectType,steps → draft version |
| POST /staff/approval-workflows/{id}/publish | owner | → published revision |
| POST /me/documents | customer | type,filename,mime,size → upload intent |
| POST /me/documents/{id}/versions | owner of record | confirmed upload → pending version |
| GET /documents/{id}/versions/{versionId}/access | authorized | → short-lived access URL; audit first |
| GET /me/notifications | customer | cursor → inbox |
| POST /me/notifications/{id}/read | recipient | → readAt |
| POST /applications/{id}/comments | authorized | body,visibility → comment |
| GET /legal/{code} | public | locale → current effective version |
| POST /me/consents | authenticated | legalDocumentId → acceptedAt |
| GET /staff/audit | owner | filters,cursor → redacted entries |
Idempotency-Key required for submit, action and consent; same request hash returns prior response, conflicting hash 409. Stale expectedVersion 409; unauthorized 403/404; validation 422. Upload storage adapter, scanner and notification provider TBD. No public endpoint for outbox, raw audit writes or approval subject creation.
