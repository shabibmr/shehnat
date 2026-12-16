# Staging security acceptance (SEC-014)

Scope: https://staging.algoray.tech, synthetic data only. No real customer evidence or money. Record date, exact deployed commit, workflow run, reviewer and outcome for each check. Never attach tokens, connection URLs, authenticator setup keys or private evidence to the report.

## Deployment and automated evidence
- [ ] Confirm staging Supabase Data API disabled in dashboard; public grants remain blocked.
- [ ] Confirm dedicated deployment account/host isolation (Docker access is effectively root).
- [ ] Confirm both finance funding gates remain false.
- [ ] Deploy main through approved GitHub staging workflow, with existing secrets and MFA flag false until provider setup.
- [ ] Confirm startup log reports expected direct role and verified TLS 1.2/1.3; no secrets.
- [ ] Confirm real ClamAV probe passes clean/EICAR rejection and missing-scanner fail-closed.
- [ ] Confirm public acceptance workflow step passes HTTPS, baseline headers, health, anonymous denial, invalid token denial and absence of exposed Swagger JSON.
- [ ] Validate complete source-restricting CSP compatible with Firebase; baseline anti-framing policy alone does not close this requirement.

## Authenticated manual UAT
- [ ] Confirm Identity Platform and TOTP configured; review billing first.
- [ ] Provision a synthetic staff reviewer via audited CLI, using independently verified Firebase identity.
- [ ] Test owner and reviewer MFA enrollment and challenge; invalid codes denied; Google-only staff token denied when enforcement is enabled. Verify recovery procedure before enforcement.
- [ ] Test customer cannot access staff API; suspended staff rejected; permission revocation effective.
- [ ] Test session refresh after 10 minutes, session expiry/recovery, same-user draft restoration and explicit logout cleanup; ensure another staff user cannot see previous user's drafts/cache.
- [ ] Test clean authenticated KYC upload, harmless EICAR test at scanner boundary, scanner unavailable rejection, cross-account denial and encrypted evidence retention.
- [ ] Verify browser sign-in and navigation, keyboard accessibility and expected CSP behavior.
- [ ] Confirm encrypted evidence/key backup and recovery, staging DB backup, and documented rollback compatibility.

## Release decision
Automated checks alone are insufficient for sign-off. Keep SEC-014 and external configuration tasks open until actual evidence and reviewer approval are recorded. Failed checks block acceptance but do not automatically roll back running containers. If deployment fails, follow the staging rollback procedure and preserve volumes and encryption keys. No production funding enablement is authorized.

| Check | Evidence/run | Result | Reviewer/date |
|---|---|---|---|
| Automated public checks | | Pending | |
| Runtime TLS and scanner | | Pending | |
| Firebase MFA and session UAT | | Pending | |
| Supabase settings and host isolation | | Pending | |
| Document access and backup | | Pending | |
| Final acceptance | | Pending | |
