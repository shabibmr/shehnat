# Local and release verification runbook

## Mac commands

From production/deal_broker on the integrated branch:

    bash scripts/verify-release.sh all --disposable-db

Use web, android or ios instead of all to limit native builds; web always runs.
Use --backend for database-free backend suite (skips expected and not E2E).
Install the exact Flutter CI pin, Node 24+, Python 3, Docker and psql; native
builds need JDK 17/Android SDK and Xcode. Regenerate the integrated lockfile
separately with reviewed dependency changes before running enforce-lockfile.
Never run on a production database. The disposable runner provisions only
its own PostgreSQL container and mirrors existing CI roles/race scripts.
Do not store logs in Git. Review and sanitize before sharing.

## Performance and resource protocol (not measured)

Use profile builds and synthetic data; record commit, device, OS, network,
dataset size, cold/warm conditions and repetitions. Measure first usable
screen and navigation latency, frame build/raster times and jank, API p50/p95
with bounded pagination, and memory after repeated account switches and
document operations. Use Flutter DevTools and platform profilers; record
baseline then obtain approved thresholds. Never label arbitrary thresholds
as accepted or publish real account data.

## Cross-role UAT

Broker A and unrelated Broker B, Investor and independent Admin/Treasury
must exercise registration/KYC return/reject/approve, listing corrections,
funding and expiry, assigned execution/evidence, expenses, sale/receipt
verification, overrun and withdrawal recovery. Assert isolation with known
existing foreign IDs, duplicate keys and altered amounts, restrictions,
financial conservation, and unchanged state on denial. Block unavailable
settlement, top-up, payout and provider features rather than enable gates.
Record expected/actual, evidence and reviewer; repeat on English/Arabic,
small/large layouts, screen reader and physical iOS/Android devices.

## Release and rollback (not authorized or rehearsed)

Require clean integrated SHA, successful local/CI evidence, restricted runtime,
migration inventory, isolated staging, scanner/storage verification, approved
financial rules and providers, real device and signing checks, independent
UAT and explicit owner approval. Obtain verified deployment and rollback
commands from environment owners; no invented commands. Rehearse rollback in
staging; do not reverse immutable ledger records or destructive migrations.
Record artifact digest, previous compatible build, backup/restore validation,
responsible owners, escalation channels and change window.
Monitor auth denials, error rates/latency, outbox backlog, scanner failures,
ledger reconciliation, duplicate/uncertain transactions and payout exceptions.
Use redacted alerts; verify monitoring and support contacts before sign-off.
No deployment or activation from this branch.

## Manual GitHub Actions on shehnat-mac-mini

Register the dedicated runner with the custom label `shehnat-mac-mini` in addition
to `self-hosted` and `macOS`. The runner name must also be shehnat-mac-mini.
Install the pinned Flutter SDK and required tools in the runner service's PATH.
Only manually dispatch reviewed, trusted branch code on this persistent machine.
The existing workflow's GitHub-hosted jobs are skipped for this mode.

From a machine authenticated with GitHub CLI:

    gh workflow run production-deal-broker.yml --repo shabibmr/shehnat --ref feat/dbr-13-testing -f runner_target=mac-mini -f mac_target=all -f mac_backend=disposable-db

Change ref to feat/deal-broker-app after consolidation. For Flutter only use
mac_backend=none; for non-database backend tests use mac_backend=unit.
The workflow publishes only step results and test counts in the job summary.
Logs remain local to the checkout; review before sharing. No automatic
Mac mini job on push or pull request. Runner availability is not verified.
