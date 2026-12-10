# Production database baseline — v0.4
All 74 catalogue tables have authored PostgreSQL 18 definitions across seven migrations. This is schema coverage, not operational completion or production readiness. No migration or smoke test has been run against PostgreSQL in this authoring session.
| Migration | Tables | Status |
|---|---:|---|
| 001 foundation | 10 | authored |
| 002 party | 11 | authored |
| 003 common services | 16 | authored |
| 004 financial engine | 9 | authored |
| 005 trade management | 15 | authored |
| 006 trade finance | 9 | authored |
| 007 settlement | 4 | authored |
## Required next work, in order
1. Fresh PostgreSQL 18 execution of all migrations, seeds and smoke tests; fix failures in forward migrations, review prior test false-positive risks (001 immutable snapshot test catches its own exception). Add CI and multi-session tests. Verify exact schema and restore.
2. Harden privileges and trusted actor binding; audit all SECURITY DEFINER functions and search_path, restrict schema CREATE and direct DML, ensure consistent lock ordering across common and ledger operations. Resolve ledger guard/hold and direct journal bypass risks.
3. Complete reference countries, auth, KYC evidence, legal policies and storage/scan/worker infrastructure; publish onboarding only after acceptance.
4. Extend typed approval/document subjects to listing versions, waivers, shipment changes, expense/funding/utilization/resolution, withdrawal and settlement versions. Freeze full reviewed record sets; domain adapters enforce role, version, evidence and maker-checker.
5. Implement financial domain adapters, exact journal linkage/global exclusivity, idempotency, escrow ownership, funding and expense budgets, utilization-to-payment relation, stage monotonicity, cancellation and refunds. Remove gates only via tested activation migrations. No raw posting endpoint.
6. Finalize Financial Business Rules and Sharia/compliance approval, rounding, shareholder treatment, zero payout/negative capital edge cases, restricted payout holds, correction policy and actual payment providers. Implement calculator and settlement adapter, run conservation and concurrency tests.
7. Implement APIs, frontend integration, operational monitoring, deployment acceptance and security review. No real funds before all release gates.
## Known scope choices
Individuals only, one login/party, multiple business capacities; public PostgreSQL schema, UUIDv7; internal signed transfer ledger (not statutory general ledger); provider-independent payment scaffolding. Demo preserved. Draft gates are intentional, not complete business functionality. No seed contains actual capital or approved financial policy.
## Entry points
[Documentation index](README.md), [schema catalogue](database/SCHEMA_CATALOGUE.md), [database execution instructions](../../database/README.md), [settlement rules draft](settlement/FINANCIAL_RULES_DRAFT.md).

## Engineering follow-up (2026-12-10)
[Validation and hardening](database/VALIDATION_HARDENING.md) · [Financial rules candidate](financial-rules/FINANCIAL_BUSINESS_RULES.md) · [Technical architecture](architecture/TECHNICAL_ARCHITECTURE.md) · [Initial execution adapters](architecture/EXECUTION_ADAPTERS.md). Migrations 008–009 add no tables. CI results must be checked separately; full adapters and policy sign-off remain release gates.
