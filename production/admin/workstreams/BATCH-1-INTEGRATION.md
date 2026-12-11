# Batch 1 integration candidate — 2026-12-11

Base main: 2634354bebcc75eeb52f6239a7c668ce5168e808

Parents (preserved original workstreams):
- kyc: 3089d240c83b9f653a074db4be398025b31ac9d8
- iam: de0930a67feca8fc021e4a49b8216b2e851b3a82
- review-queue: 35f9f9d97314f246cd52ba4dea017d4a78d579dd
- deal-broker: 87cc39f56b9462950fbe4e69683302724a54d1a7
- audit-notifications: aa45efe8dfe84faa84b61e1043cda85ec191ed4a

All 58 unique workstream paths included. The three differing shared files app.ts, App.tsx and Layout.tsx are reconciled; shared design acceptance document is byte-identical. The integrated candidate adds a bounded, transactional staff assignment notification using existing approval actions and notifications; no external dispatch, raw template, or sensitive payload projection. The combined contract inventory and assignment notice regression are authored, not executed.

PR #79 at f6a6edf6: open, mergeable=false and nine failed prior workflows; preserve separate ADM-010/011/012 work, do not import its unverified backend changes or generated types. Coordinate additive Batch 1 routes during final reconciliation; exact generated declaration required from actual generator. PR #72 at af341ae7: open; existing recipient-scoped delivered in-app/read_at contract compatible by source inspection with 086; actual combined migration/CI not proven. No duplicate table or index. Merged PR #66 already in base.

Staff provisioning remains verified Firebase/operator-only. No unverified identity binding added. Initial exposure approval history, full audit export policy, lifecycle/assignment concurrency and actual browser/financial/DB acceptance remain outstanding. Existing bounded export preserved. No task completion claimed. No live migrations, Firebase changes, deployment or financial gate changes. No canonical tracker updates until accepted. All original branch heads left untouched.
