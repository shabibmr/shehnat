# Access matrix and state transitions
| Operation | Customer | Reviewer | Owner | Operations/finance |
|---|---|---|---|---|
| Submit application evidence | own | no | support by policy | no |
| Read application evidence | own | assigned/eligible | need-to-know | no unless explicit later grant |
| Approve/reject/return | no | eligible + assignment | eligible override | no in onboarding |
| Configure/publish workflow | no | no | yes | no |
| Cancel approval request | no | no | eligible owner | no |
| Legal publication | no | no | yes | no |
| Consent | self | self | self | self |
| Notifications | own | own | own | own |
| Read audit | no | no | yes | no |
| Internal comments | no | eligible | yes | explicit domain grant |
Workflow draft→published→retired. Approval pending→approved/rejected/returned/cancelled; step advancement inside pending; terminal immutable through service grants. Document active→archived; scan pending→clean/rejected; new version for replacement. Legal draft→published→retired. Notification/outbox pending→processing→delivered/published or failed→processing; dead after retry policy; expired processing lease reclaimable. Idempotency processing→completed in same transaction. Comments, consents and audit append-only. Deny by default and apply subject/ownership checks.
