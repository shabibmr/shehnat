# Initial API contract — draft, not implemented
Base /api/v1, JSON over TLS. Bearer access token subject to issuer decision. UUID strings, ISO UTC timestamps, integer cents encoded as decimal strings to avoid JavaScript precision loss. Error envelope {code,message,fieldErrors,requestId}; 400 validation, 401 auth, 403 forbidden, 404 inaccessible, 409 stale/conflict, 422 business rule. Pagination cursor + limit; allowlisted sort. Mutations carry If-Match version where applicable; creation/submission accept Idempotency-Key (enforcement later).
| Method/path | Actor | Request / response |
|---|---|---|
| POST /auth/register | public | email,password,firstName,displayName → userId,partyId,status |
| POST /auth/login | public | email,password → token response per auth provider |
| GET /me | authenticated | → user, party summary, approved capacities |
| GET/PATCH /me/party | customer | allowed profile fields → masked party,version |
| GET/POST /me/addresses | customer | address fields → id,version |
| GET/POST /me/contacts | customer | contactType,value → masked contact |
| GET/POST /me/bank-accounts | customer | bank fields → id,lastFour,status; never return ciphertext |
| GET/POST /me/applications | customer | applicationType → id,status |
| POST /me/applications/{id}/submit | owner of record | submission,evidence references → revision,status |
| GET /staff/applications | reviewer/owner | filters → review queue |
| POST /staff/applications/{id}/decisions | assigned reviewer/owner | revision,decision,reason → status; unavailable until engine |
| GET /meta/countries | public | → active code,name, applicable restrictions |
| GET /meta/categories | authenticated | → active categories |
| GET/PATCH /staff/settings/{key} | owner | typed value,version → masked setting |
| POST /staff/parties/{id}/roles/shareholder | owner | reason → designation; audit required |
Reject unknown fields; prevent mass assignment of approval/status fields. No application decision endpoint enabled until common services delivered. Full OpenAPI schemas and token provider contract pending.
