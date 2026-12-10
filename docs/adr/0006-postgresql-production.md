# PostgreSQL 18

Status: proposed
Date: 2026-12-10

## Decision
Proposed deployment target; native uuidv7 and transactional constraints. Confirm host support.

## Context and consequences
Production design, separate from demo. See [architecture](../production/architecture/DATABASE_ARCHITECTURE.md). Preserve existing ADRs; unresolved policies are not authorised by this record.

## Amendment — 2026-12-10
PostgreSQL 17 is the owner-selected deployment baseline for Supabase staging. Migration 000 provides UUIDv7 on PostgreSQL 17 without changing 001–027 or existing identifiers. CI targets 17. PostgreSQL 18 native UUIDv7 is retained where available; no in-place downgrade is implied. Compatibility is subject to successful regression CI and staging security checks.
