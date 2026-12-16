# Specialized partial-payment shortfall settlement — proposed decision

Status: **owner instructed development to proceed on 14 December 2026; not live activation, publication or signed release authority.** Cycle 18 dependency; primary delivery Cycle 20 / BE-20-R5. Prior confirmed collection policy: [BE-17](../trade-finance/SHIPMENT_SALES_RECEIPTS.md). Prior confirmed financial items: [v1.1 register](../financial-rules/SHEHNAT-FBR-001-v1.1-IMPLEMENTATION.md). Existing collection approval has no journal or settlement authorization.

## Proposed narrow policy for approval

1. Permit settlement of an original confirmed sale with a single independently approved partial-payment shortfall, only after all shipments' operational stage 5, resolved collection, actual bank receipt verification, exact escrow reconciliation, and fully paid verified expenses. Keep full nonpayment, overpayment, resale/insurance/salvage, shareholder, retention, exceptional loss, refunds and multiple shortfalls outside this initial scope.
2. Calculate distributable amounts using actual confirmed cash received, not the unpaid invoice amount; apply the pinned approved v1.1 cost, capped fee, manager share, loss sharing and exact contributor allocation rules. No fee or manager profit share on a loss. Unpaid invoice creates no cash, wallet credit or assumed accounting receivable. Keep the original invoice and approved shortfall immutable; do not imply debt forgiveness.
3. Require a separate independent financial decision over exact reviewed source and candidate hashes, latest rule/version, reconciled journal plan and documented evidence. Revalidate under the common writer locking protocol, preserve original bank claims and execute only through a separately gated atomic command. No ordinary-path exception or caller-supplied payout.
4. Keep late collections separate from the original posted settlement: use the existing separately authorized receipt and original-contributor recovery rules (no second fee or manager share, Treasury principal/profit evidence and exact independent approval). Cumulative receipts, offsets, fee adjustment, subsequent corrections and exceptional cases remain blocked pending specific approved policy.
5. Preserve separate investor-completion/listing-closure requirements; no inferred final business closure, provider activation, live migration, deployment or new rule publication. Confirm signed specification and Sharia/compliance evidence before release.

Owner responded “Proceed” to the six-point policy proposal on 14 December 2026. Interpret as development approval for this narrow scope; no additional commercial policy is inferred. Approval of development does not authorize live posting or rule activation. The nonposting preview only evaluates the already reviewed source/candidate and retains every original blocker.

## Implementation boundary

The new operator-only preview verifies the actual reviewed shortfall source digest, latest independently reviewed calculation, current source, one-shortfall scope, verified receipts and paid expenses, exact cash reconciliation and reference destination totals. It returns a hash-bound nonposting preview; no financial decision, journal, receivable, source freeze or lifecycle transition is produced. A dedicated disabled financial-approval adapter now accepts the exact preview and persists an independent immutable financial decision. Positive posting still requires a separate execution adapter and a lifecycle/closure design that cannot bypass existing guards.


Atomic dedicated posting and separate closure guard authored in 182/183. No final listing closure, stage 6, or receivable recognition. Fresh integration acceptance required; positive late recovery remains pending.
