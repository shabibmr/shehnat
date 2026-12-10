# Atomic ledger posting and reversal
Status: proposed implementation detail, 2026-12-10
Use a single trusted PostgreSQL posting function, READ COMMITTED, canonical idempotency payload, sorted account locks, derived balances, append-only journal and exact compensating reversal. Only external clearing may go negative. Keep provider payment and payout activation gated until verified integration and typed approvals. See ../production/financial-engine/LEDGER.md. Runtime role grants and concurrency validation required.
