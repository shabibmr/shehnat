# Stored draft reconciliation
Draft source preview now cross-checks the baseline settlement_validation view (migration 007) and exact signed treasury allocation result against the stored treasury_profit_cents field in the same MVCC statement. Missing or inconsistent evidence fails closed. This is independent structural reconciliation, not a new fee/allocation policy, a posting command, source freeze or authorization. Treasury result semantics require final policy acceptance. Regression cases authored; SQL execution, integration with BE-21 and current main remain required.

## Iteration 10
Reject malformed stored revision, approved listing identity and noncanonical escrow balance at the source boundary. Add positive exact-cent review revalidation and unchanged-total identity mutation regression. No financial posting, durable source freeze or approval. Fresh acceptance pending.
