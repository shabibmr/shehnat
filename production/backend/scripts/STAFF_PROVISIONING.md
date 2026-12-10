# Staff provisioning (SEC-012)

Operator-only CLI for staging. Not a public API and not part of the restricted Fastify runtime. It requires an existing active owner and an independently authenticated database administrator with the necessary table permissions. The supplied owner ID is an audit attribution, not proof of the operator's identity; verify the operator and owner's authorization outside this script and retain the approved request. Do not grant the API role staff administration privileges.

1. Have the intended staff member sign into the correct Firebase project. Independently verify the UID and verified email in Firebase Authentication; never rely on a supplied email or UID alone.
2. On a trusted operator machine, set STAFF_ADMIN_DATABASE_URL securely to the intended staging DB using verified TLS. Never place privileged credentials on the public host or in frontend configuration.
3. In production/backend, install dependencies and run:

```sh
node scripts/staff-provision.mjs --action create --issuer https://securetoken.google.com/shehnat-staging --uid FIREBASE_UID --email STAFF_EMAIL --role reviewer --actor-id EXISTING_OWNER_UUID --reason "Approved request reference"
```

Default is dry-run (transaction rolls back). Repeat with --apply only after reviewing the result. Supported actions: create, grant, revoke, activate, suspend. Grant/revoke require --role (owner, reviewer, operations, finance); create requires verified email. Other actions resolve target only by issuer and UID. The last active owner cannot be removed. Existing customer identities are never converted. Disabled accounts require separate recovery.

Use synthetic accounts for staging, never real investor data. The script checks the existing local owner, uses parameterized queries, serializes role/status mutations, and appends an audit entry in the same transaction. It does not create Firebase identities, verify Firebase email itself, revoke provider sessions, or bootstrap the first owner. No-op operations do not create duplicate audit records. The database administrator can bypass controls by issuing direct SQL; restrict operator access accordingly.

Run integration tests against a disposable migrated database only. Do not set DATABASE_URL to staging when running npm test.
