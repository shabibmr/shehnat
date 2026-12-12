# Bounded provider verification and recovery
Verification and lookup now race a combined caller cancellation and 10-second diagnostic deadline, including adapters that do not cooperate with cancellation. Verification failures remain sanitized; interrupted lookups remain unavailable, not proof of a failed charge or retry authority. A deadline bounds the caller, not the underlying uncooperative provider task. Real provider signature algorithms, replay-window and environment binding, provider-specific outcome guarantees and configuration remain outstanding. No public webhook, payment credit, payout or provider activation. Tests authored; acceptance deferred.

## Batch 2 remediation
Correct TS2345/TS18046/TS2488 in jobs 150477897520, 150477897490, 150477897455 by projecting a typed allowlisted receipt with bounded reason codes and UUID validation. Regression authored. Provider approval, public webhook, durable finality, live posting and payout remain blocked; fresh CI required.

## Owner-approved residual scope (PR #88)
Gated diagnostic and recovery foundations accepted at eb0e6280; backend 187/187 and PG18 187/187 passed. BE-25-R1 real provider/signature/webhook/durable ingestion and BE-25-R2 approved wallet posting/payout/fees/reversals/recovery/reconciliation remain open. Provider and financial policy decisions remain mandatory; no live activation.
