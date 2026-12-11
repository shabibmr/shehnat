# ADM-017 / ADM-089 / ADM-090 staging rollout

Engineering preparation only. No external configuration, migration, live deployment or seed has been executed by this change.

## Before deployment (ADM-089)
- Confirm the dedicated Supabase staging project txrbbjsksexhoyqcmjsp, disable Data API, verify restricted role and both finance.internal_funding_enabled and finance.treasury_funding_enabled explicitly false with a read-only operator query. Check all missing migration filenames against the actual history; do not rerun applied migrations.
- Confirm host isolation, verified SSH fingerprint, TLS and backup of encrypted evidence and its key. The deployment preflight pins the existing staging Firebase project, issuer, JWKS and restricted session pooler; it intentionally rejects other projects, transaction poolers and insecure TLS. Change these constants only through reviewed configuration changes.
- Set GitHub environment variable REQUIRE_STAFF_MFA explicitly to false for initial provider preparation or true for enforcement. No implicit default. Review public-origin CSP with a browser; the existing baseline is not a complete allowlist.
- Use the existing main-only deployment workflow. Retain workflow run, TLS and real scanner evidence. Never enable funding or run database smoke fixtures on staging.

## MFA (ADM-017)
1. In Firebase shehnat-staging, confirm billing approval, upgrade to Authentication with Identity Platform, enable TOTP, and confirm the staging authorized domain.
2. Provision independently verified synthetic staff via the audited staff CLI (see backend/scripts/STAFF_PROVISIONING.md). Use two distinct staff identities, one for the Google-only negative test and one for TOTP. Establish audited owner recovery before enforcing.
3. Set REQUIRE_STAFF_MFA=true, deploy, enroll and challenge via Admin. Verify invalid codes, sign-out, session expiry, recovery and owner access manually.
4. From a trusted operator workstation, securely supply fresh Firebase ID tokens (under 10 minutes old) via UAT_SINGLE_FACTOR_TOKEN, UAT_TOTP_TOKEN, UAT_CUSTOMER_TOKEN. Use dedicated verified test Gmail accounts named shehnat.uat.<alphanumeric-case>@gmail.com, never a real staff/customer identity; verify ownership independently. Never put tokens in shell history, command-line arguments, CI artifacts, tickets or source.
5. Run node production/staging/synthetic-uat.mjs mfa. It checks live API denial of Google-only staff, TOTP staff access, customer access and customer denial from staff APIs; it does not establish browser enrollment or recovery.

## Synthetic customers (ADM-090)
Create dedicated staging Firebase identities manually and verify their emails and UID. Use a separate identity for each planned investor/broker case; the tool pins the staging origin/project, rejects non-test email naming, verifies registration eligibility through the actual server and never calls money APIs. Naming is a safety filter, not proof of identity ownership.
- Securely set UAT_CUSTOMER_TOKEN for the chosen identity.
- Run node production/staging/synthetic-uat.mjs seed for read-only preflight.
- After reviewing eligibility and confirming both funding gates closed, run node production/staging/synthetic-uat.mjs seed --apply. It registers only the synthetic customer through the normal authenticated API; repeated runs verify the existing fixture rather than overwrite it.
- Repeat for separate investor and broker candidates. Complete KYC/manager registration through the actual app with invented data and visibly watermarked synthetic evidence; do not use real IDs, bank details, money, or third-party personal data.
- Record the fixture labels, scenario outcomes, deployed commit and operator sign-off without tokens. No automatic destructive cleanup: suspend/revoke test accounts via approved procedures and preserve audit records.

The seeder intentionally creates only base customer accounts. KYC submissions, broker role approval, listing/operations fixtures and financial simulations remain separate controlled UAT. Neither the checks nor the seed command establish live acceptance without actual evidence.
