# Settlement constraints and indexes
- `CREATE INDEX ix_settlements_status ON settlements(status,created_at)`
- `CREATE INDEX ix_settlement_allocations_contribution ON settlement_allocations(contribution_id)`
- `CREATE INDEX ix_settlement_distributions_version ON settlement_distributions(settlement_version_id)`
- `CREATE UNIQUE INDEX uq_settlement_allocation_distribution ON settlement_distributions(allocation_id) WHERE allocation_id IS NOT NULL`
- `CREATE INDEX ix_settlement_beneficiary ON settlement_distributions(beneficiary_party_id)`
Unique listing settlement; composite version and listing FKs; capital and payout arithmetic checks, no negative distributions, immutable rows, account/beneficiary checks, draft-only state gate. Diagnostic view checks aggregate conservation and category totals without join fan-out. It does not validate completeness, correct formula, source snapshot, individual treasury diversion, eligible shareholders or all per-allocation distribution amounts. Proposal children can still be appended during draft; future activation must freeze exact set before review. No production posting or approval.
