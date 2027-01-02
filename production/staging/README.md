# SHEHNAT staging deployment

Staging only; synthetic data. Separate from the existing demo site. Supabase staging project txrbbjsksexhoyqcmjsp previously had migrations through 039. Verify the actual applied migration inventory before deploying current main; apply only reviewed missing migrations in order with a separate privileged migration operator. The restricted runtime must never perform DDL. Do not re-run already applied migrations. Both funding flags must remain false. Backend startup rejects overprivileged database connections.

## Server setup (once)

Use a dedicated Linux deployment account with an SSH key and Docker Compose v2. Docker group membership grants effective root access: use a dedicated isolated staging host or rootless Docker; do not treat this account as low privilege on a shared server. Do not grant access to an unrelated production host. Ensure sufficient RAM for clamscan (at least 4 GB recommended for staging), disk and outbound HTTPS to Google (Firebase) and ClamAV. The workflow creates ~/shehnat-staging. It transfers only the exact Git revision, never pulls or overwrites the demo checkout.

Install a verified public SSH key in the deployment account's authorized_keys. Obtain the server host key fingerprint through a trusted administrator console; verify it before populating STAGING_SSH_KNOWN_HOSTS. Configure a staging-only HTTPS hostname and reverse proxy to 127.0.0.1:18080. Do not publish backend port 8080. Example host nginx location:

```nginx
location / {
  proxy_pass http://127.0.0.1:18080;
  proxy_set_header Host $host;
  # Overwrite, never append: the API rate-limits by this address.
  proxy_set_header X-Forwarded-For $remote_addr;
  proxy_set_header X-Forwarded-Proto https;
  client_max_body_size 8m;
  proxy_read_timeout 60s;
}
```

Use TLS certificates on that host. Admin SPA must be at the origin root, not a subpath.

## Firebase Authentication

Staff sign in with Google through Firebase Authentication (project `shehnat-staging`). In the Firebase console enable Authentication → Sign-in method → Google, and add the staging HTTPS hostname under Settings → Authorized domains. Staff MFA needs the Identity Platform upgrade (billing). The backend verifies Firebase ID tokens: issuer `https://securetoken.google.com/<project>`, audience `<project>`, signing keys from the Google securetoken JWKS. The Admin SPA refreshes its ID token when older than 10 minutes because the backend rejects tokens issued more than 15 minutes ago. A staff user row must exist with `oidc_issuer` = the issuer above and `oidc_subject` = the Firebase UID; provision staff through an audited admin process.

## Secrets

Create GitHub environment **staging**, restrict deployment to main, enable required reviewers if available. Add environment secrets:

- STAGING_HOST, STAGING_SSH_USER, STAGING_SSH_KEY, STAGING_SSH_KNOWN_HOSTS
- STAGING_DATABASE_URL (copy session pooler host/port 5432 from Supabase Connect; use the existing restricted login (shehnat or shehnat_api; the pooler username is <role>.<project-ref>) and its password; percent-encode password; verify TLS with the appropriate trusted CA)
- OIDC_ISSUER, OIDC_AUDIENCE, OIDC_JWKS_URL (Firebase values above)
- FIREBASE_API_KEY, FIREBASE_PROJECT_ID (public web config)
- KYC_ENCRYPTION_KEY_HEX (generate once using openssl rand -hex 32 on trusted host; retain securely and back up; never rotate without a key migration)

Optional, for staff usernames and passwords in Admin: STAFF_LOGIN_SERVICE_ACCOUNT, the JSON on one line of a Firebase service account that may only create, update and delete logins. Do not reuse the push worker's key. **The deployment workflow does not pass it on yet**; add it to the workflow's settings list before relying on it, because each deployment rewrites `staging.env`. Email/Password sign-in must also be on in Firebase.

Never paste secrets into chat or commit them. The workflow stores the env file mode 600 outside the release checkout. Keep encryption key stable across redeployments. If TLS validation requires a Supabase CA, configure the trusted CA on the backend before deploying; never disable validation.

## Deploy

GitHub Actions → Deploy SHEHNAT staging → Run workflow on main. The workflow checks SSH host keys and uploads the selected revision. It initializes ClamAV signatures, starts the update daemon (12 checks per day), backend and same-origin Admin proxy, waits for readiness, then probes the real scanner. Persistent Compose volumes retain encrypted evidence and signature databases across releases. Do not use docker compose down -v. Back up the evidence volume and encryption key separately. Scanner failure blocks uploads; startup readiness checks DB and restricted login, not Auth0 sign-in.

After deployment verify HTTPS, Firebase MFA and real staff onboarding, KYC/manager upload and review, cross-party denial, actual scanner rejection of a standard EICAR test file in staging, wallet/listing reads and funding-disabled responses. No production data or money. The current package does not provision DNS, certificates, Auth0 tenant, host account or database passwords; these are administrator tasks. Rollback requires redeploying a known compatible backend revision, preserving data volumes and encryption key; schema rollback is not automated.

## Staff TOTP MFA rollout (Task 01)
After enabling Identity Platform and TOTP in Firebase, set the GitHub staging environment variable `REQUIRE_STAFF_MFA=true` and deploy. The deployment workflow requires an explicit true or false value; false is permitted only during the existing staging rollout to prevent locking out the owner before provider setup. The backend now defaults MFA on in deployed environments; the temporary exception requires the explicit staging Compose marker and the documented shehnat-staging Firebase issuer and audience. Other deployed environments reject false. Complete provider setup and authenticated acceptance before release; the exception is not production acceptance. The Admin will offer enrollment to active staff denied by the backend; enrollment requires a new Google sign-in and TOTP challenge. Test on staging with a synthetic second staff identity. The backend accepts staff access only with a verified Firebase `sign_in_second_factor=totp` claim when enabled; customer access is unchanged. Do not disable MFA as a normal recovery process; verify identity, revoke sessions, and use an audited provider-admin recovery procedure. Keep setup keys out of logs, screenshots, and tickets. Verify CSP and headers at the public HTTPS origin; this change adds baseline CSP, not a full source allowlist. Never turn funding flags on as part of security testing.

## SEC-010 scanner acceptance
Deployment runs `node scripts/scanner-smoke.mjs` inside the backend container as the runtime user. This checks real ClamAV clean/standard harmless EICAR rejection, encrypted storage round-trip and unavailable-scanner failure without touching real evidence or the database. A failing probe fails the deployment workflow; it does not automatically roll back containers. Complete authenticated upload UAT separately. Never use live malware.

## SEC-004 verified runtime database TLS
Staging Compose enables `REQUIRE_VERIFIED_DB_TLS=true`; all deployed runtime configurations require verified TLS and reject false. The backend requires a PostgreSQL URI with exactly `sslmode=verify-full` and no other query options, explicitly enables certificate verification using the bundled Supabase root CA via Node trust configuration, and checks the actual client-to-pooler TLS stream and expected database role before listening. This does not independently verify pooler-to-database transport. The startup log records role and negotiated protocol only. A failed check prevents startup. CI uses disposable local PostgreSQL without staging TLS enforcement; live deployment acceptance is still required.

## ADM-017 / ADM-089 / ADM-090 rollout
See [STAGING_ROLLOUT.md](STAGING_ROLLOUT.md) for explicit deployment preflight, authenticated MFA acceptance and the opt-in synthetic customer seed command. The GitHub staging variable REQUIRE_STAFF_MFA must now be explicitly true or false.

## Effective Compose preflight (STG-01)
The deployment host must have Node.js 22+ installed and Docker Compose v2 with JSON config output. Before build or container changes, the deployment script pipes the effective Compose model directly to the fail-closed validator. Do not print or save rendered Compose JSON: it contains credentials. From the staging directory, the same read-only check can be run with `docker compose --project-name shehnat-staging --env-file "$STAGING_ENV_FILE" -f compose.yml config --format json | node compose-preflight.mjs` using the private mode-600 environment file. This does not establish host isolation, firewall, TLS termination, live database configuration or financial-gate status. Record those separately before acceptance.
