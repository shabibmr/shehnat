# Staff provisioning (SEC-012)

Operator-only CLI for staging. Not a public API and not part of the restricted Fastify runtime. It requires an existing active owner and an independently authenticated database administrator with the necessary table permissions. The supplied owner ID is an audit attribution, not proof of the operator's identity; verify the operator and owner's authorization outside this script and retain the approved request. Do not grant the API role staff administration privileges.

1. Have the intended staff member sign into the correct Firebase project. Independently verify the UID and verified email in Firebase Authentication; never rely on a supplied email or UID alone.
2. On a trusted operator machine, set STAFF_ADMIN_DATABASE_URL securely to the intended staging DB using verified TLS. Never place privileged credentials on the public host or in frontend configuration.
3. In production/backend, install dependencies and run:

```sh
node scripts/staff-provision.mjs --action create --issuer https://securetoken.google.com/shehnat-staging --uid FIREBASE_UID --email STAFF_EMAIL --role reviewer --actor-id EXISTING_OWNER_UUID --reason "Approved request reference"
```

Default is dry-run (transaction rolls back). Repeat with --apply only after reviewing the result, using the same approved current version for mutations. Supported actions: create, grant, revoke, activate, suspend. Create requires verified email and uses the existing operator-only `iam_provision_staff` command (including separately authorized owner enrollment). It does not synthesize a local email-verification timestamp. The other actions require `--version CURRENT_VERSION` and resolve the target only by issuer and UID. Grant/revoke of existing staff support reviewer, operations and finance. All existing-staff mutations delegate to `owner_staff_manage`, preserving self/owner-target denial, final active-role protection, pending assignment protection, version/token-version changes and canonical audit records. Owner-account changes and disabled-account recovery require a separately authorized operator procedure; this CLI cannot perform them. Existing customer identities are never converted. Duplicate/no-op or stale commands are rejected by the authoritative command, not silently treated as success.

Example (review first, then repeat with --apply only when authorized):

```sh
node scripts/staff-provision.mjs --action grant --issuer https://securetoken.google.com/shehnat-staging --uid FIREBASE_UID --role finance --version CURRENT_VERSION --actor-id EXISTING_OWNER_UUID --reason "Approved request reference"
```

The returned version is the proposed version on dry-run, not a committed receipt. The shell wrapper `database/staff-admin.sh` uses the same management command for activate/suspend; enrollment remains operator-only.

Use synthetic accounts for staging, never real investor data. The script checks the existing local owner, uses parameterized queries and delegates role/status mutations and atomic audit to the database commands. It does not create Firebase identities, verify Firebase email itself, revoke provider sessions, or bootstrap the first owner. Failed operations do not create audit records. The database administrator can bypass controls by issuing direct SQL; restrict operator access accordingly.

Run integration tests against a disposable migrated database only. Do not set DATABASE_URL to staging when running npm test.
