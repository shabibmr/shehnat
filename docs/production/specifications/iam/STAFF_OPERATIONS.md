# BE-02 IAM slice

Apply migration 041 using the reviewed migration owner before deploying the new backend. No new runtime role membership is required: the reviewer picker is granted to the existing staff-review capability only.

GET /api/v1/staff/approvals/:id/reviewers returns {items:[{id,email}],hasMore}. It uses the authenticated actor, requires application.review and the current request assignment authority, excludes inactive users, wrong workflow roles, makers and users missing listing.review for listing requests. Results are capped at 100. Existing assignment POST rechecks eligibility inside its transaction. Treasury uses its existing separate workflow.

Operator provisioning: verify the Firebase project, UID and verified email independently in the Firebase console. Run database/staff-admin.sh provision with DATABASE_URL (migration/operator credentials, never API credentials), OWNER_ID (existing active owner UUID), FIREBASE_PROJECT_ID, FIREBASE_UID, STAFF_EMAIL, STAFF_ROLE and REASON. The database atomically creates the bound staff user, one initial role and an audit record. Duplicate identities fail rather than link or replace an existing account. First-owner bootstrap is not supported. Staff email verification is an operator responsibility; no password is created. The script records an owner attribution; operator database access must be separately controlled and logged.

For suspend/activate use OWNER_ID, STAFF_ID, STAFF_VERSION and REASON. Owner targets and disabled accounts are excluded. Suspension blocks subsequent authenticated API requests through the existing actor status check; it does not revoke Firebase tokens or cancel in-flight requests. An owner can reassign pending requests belonging to suspended reviewers. Revoke provider sessions separately before reactivation. Role changes after provisioning, full staff administration UI/API, reviewer pagination, and provider session revocation are deferred. Never use real credentials in CI.

Validation: database/validate.sh runs the new smoke file; npm test runs the picker HTTP tests. Review positive real-database assignment and concurrency coverage before staging acceptance. No financial gate changes.
