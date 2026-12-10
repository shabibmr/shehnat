# Trade constraints and indexes
- `CREATE INDEX ix_listings_manager ON listings(manager_party_id,status)`
- `CREATE INDEX ix_listings_status ON listings(status,created_at)`
- `CREATE INDEX ix_listing_parties_version ON listing_parties(listing_version_id,role_code)`
- `CREATE UNIQUE INDEX uq_listing_manager ON listing_parties(listing_version_id) WHERE role_code='manager'`
- `CREATE INDEX ix_listing_history ON listing_status_history(listing_id,created_at)`
- `CREATE INDEX ix_market_version ON listing_market_assessments(listing_version_id)`
- `CREATE INDEX ix_shipment_items ON shipment_items(shipment_id)`
- `CREATE INDEX ix_shipment_steps_stage ON shipment_steps(shipment_id,stage_id)`
- `CREATE INDEX ix_plan_changes ON shipment_plan_changes(shipment_id,created_at)`
- `CREATE UNIQUE INDEX uq_step_template_published ON step_templates(code) WHERE status='published'`
- Unique escrow listing FK, exactly escrow accounts have listing_id.
- Immutable version header, current draft child edits only; submission locks plan, checks totals, stage coverage, manager link.
- Immutable history and draft-only template edits.
- Derived progress and plan total views; no writable stage column.
- Gate live/approved states, execution and plan change outcomes until adapters.
Remaining: privilege boundary, actor audit, sequential revision enforcement, eligibility/exposure/concurrency, typed approval/evidence references, reviewer revisions, waiver and market policy, monotonic stage history, approved live change implementation. Draft terms header may require new version for edits. Goods cost must not be duplicated in step costs. Runtime SQL validation pending.
