# SHEHNAT staging deployment

Staging only; synthetic data. Separate from the existing demo site. Supabase migrations 001–039 and staging isolation policies are already applied to project txrbbjsksexhoyqcmjsp. Do not re-run migrations. Both funding flags must remain false. Backend startup rejects overprivileged database connections.

## Server setup (once)

Use a dedicated Linux deployment account with an SSH key and Docker Compose v2. Docker group membership grants effective root access: use a dedicated isolated staging host or rootless Docker; do not treat this account as low privilege on a shared server. Do not grant access to an unrelated production host. Ensure sufficient RAM for clamscan (at least 4 GB recommended for staging), disk and outbound HTTPS to Auth0 and ClamAV. The workflow creates ~/shehnat-staging. It transfers only the exact Git revision, never pulls or overwrites the demo checkout.

Install a verified public SSH key in the deployment account's authorized_keys. Obtain the server host key fingerprint through a trusted administrator console; verify it before populating STAGING_SSH_KNOWN_HOSTS. Configure a staging-only HTTPS hostname and reverse proxy to 127.0.0.1:18080. Do not publish backend port 8080. Example host nginx location:

```nginx
location / {
  proxy_pass http://127.0.0.1:18080;
  proxy_set_header Host $host;
  proxy_set_header X-Forwarded-Proto https;
  client_max_body_size 8m;
  proxy_read_timeout 60s;
}
```

Use TLS certificates on that host. Admin SPA must be at the origin root, not a subpath.

## Auth0

Create an API with audience shehnat-api and RS256. Create a Single Page Application for Admin; enable Authorization Code + PKCE and configure allowed callback/logout/web origins to match the actual staging HTTPS hostname and the Admin source routes. Enforce staff MFA. Do not use the Auth0 client secret in the SPA. Staff identities and roles must be provisioned separately through an audited admin process.

## Secrets

Create GitHub environment **staging**, restrict deployment to main, enable required reviewers if available. Add environment secrets:

- STAGING_HOST, STAGING_SSH_USER, STAGING_SSH_KEY, STAGING_SSH_KNOWN_HOSTS
- STAGING_DATABASE_URL (copy session pooler host/port 5432 from Supabase Connect; use existing shehnat_api login and password; percent-encode password; verify TLS with the appropriate trusted CA)
- OIDC_ISSUER, OIDC_AUDIENCE, OIDC_JWKS_URL
- ADMIN_OIDC_CLIENT_ID (public SPA identifier)
- KYC_ENCRYPTION_KEY_HEX (generate once using openssl rand -hex 32 on trusted host; retain securely and back up; never rotate without a key migration)

Never paste secrets into chat or commit them. The workflow stores the env file mode 600 outside the release checkout. Keep encryption key stable across redeployments. If TLS validation requires a Supabase CA, configure the trusted CA on the backend before deploying; never disable validation.

## Deploy

GitHub Actions → Deploy SHEHNAT staging → Run workflow on main. The workflow checks SSH host keys and uploads the selected revision. It initializes ClamAV signatures, starts the update daemon (12 checks per day), backend and same-origin Admin proxy, waits for readiness, then probes the real scanner. Persistent Compose volumes retain encrypted evidence and signature databases across releases. Do not use docker compose down -v. Back up the evidence volume and encryption key separately. Scanner failure blocks uploads; startup readiness checks DB and restricted login, not Auth0 sign-in.

After deployment verify HTTPS, Auth0 MFA and real staff onboarding, KYC/manager upload and review, cross-party denial, actual scanner rejection of a standard EICAR test file in staging, wallet/listing reads and funding-disabled responses. No production data or money. The current package does not provision DNS, certificates, Auth0 tenant, host account or database passwords; these are administrator tasks. Rollback requires redeploying a known compatible backend revision, preserving data volumes and encryption key; schema rollback is not automated.
