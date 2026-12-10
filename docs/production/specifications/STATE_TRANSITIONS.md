# State transitions
| Entity | Allowed transitions |
|---|---|
| User | pending_verification → active; active ↔ suspended; active/suspended → disabled |
| Party | active ↔ suspended; active/suspended → closed (only with approved closure policy) |
| KYC | not_submitted → pending → approved/rejected; rejected → pending; approved → expired → pending |
| Party role | pending → active/rejected; rejected → pending; active ↔ suspended; active/suspended → revoked; revoked → pending only by authorised reapplication |
| Application | draft → submitted → under_review → approved/rejected; rejected → draft → submitted with new revision; draft/submitted → withdrawn subject to review policy |
| Compliance check | pending → running → completed/failed; retry creates new check |
| Financial rule | draft → approved → retired |
Approval and related status updates are atomic; stale revision decisions rejected. Status allowlists enforced in SQL, transition enforcement belongs to service/approval engine. Closure and renewal policies remain draft.
