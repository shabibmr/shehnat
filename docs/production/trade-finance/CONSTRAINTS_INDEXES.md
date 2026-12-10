# Constraints and indexes
- `CREATE INDEX ix_funding_requests_listing ON funding_requests(listing_id,status)`
- `CREATE INDEX ix_contributions_listing ON contributions(listing_id,source)`
- `CREATE INDEX ix_contributions_party ON contributions(party_id,created_at)`
- `CREATE INDEX ix_refunds_listing ON contribution_refunds(listing_id)`
- `CREATE INDEX ix_expenses_shipment ON shipment_expenses(shipment_id,status)`
- `CREATE INDEX ix_expense_payments_expense ON expense_payments(expense_id)`
- `CREATE INDEX ix_sales_shipment ON shipment_sales(shipment_id,status)`
- `CREATE INDEX ix_receipts_sale ON shipment_sale_receipts(sale_id)`
- `CREATE INDEX ix_utilization_receipt ON sale_proceeds_utilizations(receipt_id,status)`
- `CREATE INDEX ix_utilization_expense ON sale_proceeds_utilizations(target_expense_id,status)`
- `CREATE INDEX ix_resolutions_shipment ON shipment_resolutions(shipment_id,status)`
Composite FKs enforce listing/version and sale/shipment ownership; step belongs to expense shipment; resale uses resale sale; utilization targets another shipment in same listing. Proposal gates block decision/execution and immutable money history prevents ordinary updates/deletes. Reporting views independently aggregate to avoid join fan-out.
Activation work: enforce approved current version, eligible actor, exact journal account/amount and global journal usage, initial target/overrun bounds, refund full amount/original source, expense payment caps, receipt finality, proceeds allocation caps, evidence, approval maker-checker, transactional status transitions and privileges. Proposed records are not frozen by this migration; freeze exact revision/snapshot before review in activation adapter. No runtime validation yet.
