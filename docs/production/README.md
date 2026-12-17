# Production specifications — v0.3
New documents only. Existing demo and requirements preserved. Where prior demo differs, this is the proposed production baseline; explicit accepted decisions take precedence for the new implementation.
- [Architecture](architecture/DATABASE_ARCHITECTURE.md)
- [Standards](architecture/DATABASE_STANDARDS.md)
- [Schema catalogue](database/SCHEMA_CATALOGUE.md)
- [Data dictionary](database/DATA_DICTIONARY.md)
- [ERD](database/ERD.md)
- [Constraints and indexes](database/CONSTRAINTS_INDEXES.md)
- [Migration strategy](database/MIGRATION_STRATEGY.md)
- [IAM](specifications/iam/FUNCTIONAL.md) / [RBAC](specifications/iam/RBAC_MATRIX.md)
- [Party](specifications/party/FUNCTIONAL.md)
- [Master data](specifications/master-data/FUNCTIONAL.md)
- [Configuration](specifications/configuration/FUNCTIONAL.md)
- [Onboarding](specifications/onboarding/FUNCTIONAL.md)
- [API](specifications/API.md)
- [Validation](specifications/DATA_VALIDATION.md)
- [States](specifications/STATE_TRANSITIONS.md)
- [Tests](specifications/TEST_SPECIFICATION.md)
- [Database implementation](../../database/README.md)
- [ADRs](../adr)
Status: initial specifications and SQL drafts, not runtime-validated. Future common approval/document/audit modules required before onboarding activation. No real funds.

## Migration 003
- [Common services and shared approval engine](common-services/README.md)
37 physical table definitions of 74 logical tables; migration 003 authored, not runtime-tested.

## Migration 004
- [Financial engine](financial-engine/README.md)
46 physical definitions of 74 logical tables; authored, not runtime-tested.

## Migration 005
- [Trade & shipment management](trade-management/README.md)
61 physical definitions of 74 logical tables; authored, not runtime-tested.

## Migration 006
- [Investment & trade finance](trade-finance/README.md)
70 physical definitions of 74 logical tables; authored, not runtime-tested.

## Migration 007 — baseline complete
- [Settlement & profit distribution](settlement/README.md)
- [Consolidated baseline status and activation checklist](DATABASE_BASELINE_STATUS.md)
74 physical definitions of 74 logical tables; authored, not runtime-tested or production-ready.

## Engineering follow-up (2026-12-10)
[Validation and hardening](database/VALIDATION_HARDENING.md) · [Financial rules candidate](financial-rules/FINANCIAL_BUSINESS_RULES.md) · [Technical architecture](architecture/TECHNICAL_ARCHITECTURE.md) · [Initial execution adapters](architecture/EXECUTION_ADAPTERS.md). Migrations 008–009 add no tables. CI results must be checked separately; full adapters and policy sign-off remain release gates.

## Owner Decisions Register (2026-12-16)
- [Finalized 59-Docket Owner Decisions Register](OWNER_DECISIONS_20261216.md) — records all owner scope, financial, policy (`POL-01`–`POL-18`), Deal Broker, PR-wave, and staging rulings finalized on 2026-12-16 against `main` (`9a471f7e`).
