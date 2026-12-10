# BE-10 staging acceptance
## Automated public regression
Run node production/staging/security-acceptance.mjs against the fixed staging HTTPS origin. Checks health, headers, invalid token, Swagger absence and anonymous denial for all newly added read paths. No mutations or credentials. Deployment invokes the same script. CI fixtures test both success and failure paths. Public checks do not establish authenticated authorization or schema compatibility.
## Preflight before deployment
1. Record exact main revision and last successfully deployed revision.
2. Back up database and encrypted evidence/key using the administrator's existing procedures. Verify restore capability.
3. Verify applied migration history against 000–051 (do not infer from file names alone). Apply missing migrations in sequence under the separate migration role; never use the runtime account for DDL. Validate on disposable PostgreSQL first.
4. Confirm finance.internal_funding_enabled and treasury execution flags false; confirm restricted role and Data API isolation. No synthetic money on shared staging without an explicitly isolated test plan.
5. Deploy exact main revision via approved staging workflow; check runtime TLS, role, readiness, scanner and public regression. Record workflow ID and deployment revision.
## Authenticated UAT (synthetic accounts only)
- Owner, assigned reviewer, unrelated reviewer, approved investor, unapproved investor and broker: confirm permissions, MFA/refresh and cross-party denial.
- Registration: complete profile/legal consent, clean evidence, return/resubmit, final reject/owner reopen; ensure no bypass.
- Broker: approved default exposure, owner override reason, listing draft/plan/submit, assessment, return/terms/withdrawal; verify immutable history and audit.
- Investor: listing discovery filters/pagination, detail, progress, own portfolio, wallet filter, returns; unrelated access denied. Verify posted-only returns and no fabricated balances.
- Funding: valid authenticated requests rejected with financial_execution_disabled while gates closed; actual deposits and race cases only on disposable CI database.
- Verify owner reconciliation is restricted and non-mutating.
- Review logs without exposing tokens, evidence or private URLs. Record pass/fail, date, revision, reviewer and evidence for each scenario.
## Acceptance
Do not claim milestone acceptance solely from CI. No live schema or deployment changes in this PR. Record outstanding MFA, legal and financial approval dependencies. Roll back app only to a schema-compatible revision, retaining evidence volumes and keys.
