# Worker activity diagnostics
Added process-local worker health snapshots for startup, recent activity, stale activity and reported errors using monotonic elapsed time and caller-supplied bounded thresholds. Known idle events count as evidence of polling, not successful delivery. Unknown reports cannot refresh health. Error strings and dynamic labels are not retained. No public endpoint or production worker activation. A successful stage may reset the consecutive error counter; this is aggregate process activity, not per-family delivery assurance. BE-23 runtime wiring and alert policy remain integration work. Regression cases authored; tests not manually run.

## Batch 2 remediation
Synchronized main bf692100, preserve merged Admin/Investor routes and server-controlled request ID. Add per-family worker health to avoid a healthy registration stage masking financial/domain errors. Fresh acceptance required. Actual BE-23 wiring remains on combined candidate; no production launch or metrics endpoint.

## Owner-approved residual scope (PR #88)
Combined disposable BE-23 integration uses same leased session for permission checks/dispatch and per-family health; backend/PG18 187/187 at eb0e6280 passed. BE-28-R1 backlog/age/dead-letter metrics and BE-28-R2 exporter/alerts/restricted production supervision remain open. No production worker activation.
