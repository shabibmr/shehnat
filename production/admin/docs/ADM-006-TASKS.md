# ADM-006 task register

Baseline: 7301ca1110354db4c57c36218974ba2972981a84. Status is evidence-based; OPEN means not yet verified. DONE on 01 refers only to initial repository inspection. All dependencies reference ADM-006 suffixes. No completion implied by code authoring alone.

| ID | Task | Dependencies | Acceptance criterion | Status |
|---|---|---|---|---|
| ADM-006-01 | Audit latest main, dependencies and PRs | — | Latest commit, migration inventory and conflicts recorded | DONE (inspection only) |
| ADM-006-02 | Define local architecture and ports | 01 | Loopback-only ports, separate disposable database and signed identity service documented | PLANNED |
| ADM-006-03 | Isolated PostgreSQL 18 Compose service | 02 | Fresh PG18 starts with healthy service and isolated volumes | AUTHORED / PARTIAL; CI pending |
| ADM-006-04 | Backend and Admin startup | 02 | Actual server and Vite proxy use npm ci and local URLs | AUTHORED / PARTIAL; CI pending |
| ADM-006-05 | Start, stop, reset and health scripts | 03,04 | Documented commands work; reset explicit and local-only | AUTHORED / PARTIAL; CI pending |
| ADM-006-06 | Destructive-operation safeguards | 03 | Reject external database/hosts, shared volumes and unapproved reset | AUTHORED / PARTIAL; CI pending |
| ADM-006-07 | Migration identities and ordering | 01 | Full filenames, ordering and identity validation recorded | AUTHORED / PARTIAL; CI pending |
| ADM-006-08 | PG18 complete validation | 03,07 | All migration/seed/smoke/race tests pass, PG17 retained | AUTHORED / PARTIAL; CI pending |
| ADM-006-09 | Separate database identities | 03,07 | Actual direct restricted runtime login; owner rejected | AUTHORED / PARTIAL; CI pending |
| ADM-006-10 | Synthetic staff/customer fixtures | 07,09 | Owner, two reviewers, two finance, ops, suspended, investor, Broker reproducibly seeded | AUTHORED / PARTIAL; CI pending |
| ADM-006-11 | Registration, approval, listing and shipment fixtures | 10 | Representative assigned/unassigned, ordinary/shareholder, multi-shipment scenarios | AUTHORED / PARTIAL; CI pending |
| ADM-006-12 | Evidence and financial rule fixtures | 10,11 | Synthetic clean/missing/denied evidence; approved test rules, no gate activation | AUTHORED / PARTIAL; CI pending |
| ADM-006-13 | Isolated signed JWT/HTTPS JWKS | 02 | Ephemeral keys, actual verifier, no production bypass | AUTHORED / PARTIAL; CI pending |
| ADM-006-14 | Actual staff sign-in/out and /me | 04,10,13 | Browser uses real HTTP and persisted identity | AUTHORED / PARTIAL; CI pending |
| ADM-006-15 | Deny unauthorized roles and accounts | 14 | Customer, suspended and unprivileged routes rejected | AUTHORED / PARTIAL; CI pending |
| ADM-006-16 | Reject stale/expired/foreign/malformed tokens | 13,14 | Actual verifier rejects each without bypass | AUTHORED / PARTIAL; CI pending |
| ADM-006-17 | Restricted runtime and protected writes | 09 | Startup guard rejects owner; protected financial writes denied | AUTHORED / PARTIAL; CI pending |
| ADM-006-18 | Approval queue and assignment race | 11,14 | Real browser assignment/unassignment, stale conflict and persisted state | AUTHORED / PARTIAL; CI pending |
| ADM-006-19 | Investor KYC workflow | 11,12,14 | Real review, checks, evidence and decisions | AUTHORED / PARTIAL; CI pending |
| ADM-006-20 | Broker review and exposure validation | 11,12,14 | Individual/company review, exact exposure and decisions | AUTHORED / PARTIAL; CI pending |
| ADM-006-21 | Listing review and assessment | 11,12,14 | Ordinary listing terms, plans, evidence, refusal/approval | AUTHORED / PARTIAL; CI pending |
| ADM-006-22 | Shareholder and gate rejection | 12,14,17 | Scoped classification/waiver, closed gate, no financial side effect | AUTHORED / PARTIAL; CI pending |
| ADM-006-23 | Master data and RBAC | 11,14 | Owner reads/edits, denied reviewer writes, audit | AUTHORED / PARTIAL; CI pending |
| ADM-006-24 | Evidence, errors and recovery | 12,14,17 | Denied evidence, stale data, request failures and recovery | AUTHORED / PARTIAL; CI pending |
| ADM-006-25 | Browser framework | 02 | Real Chromium automation, no mocked API; reproducible dependency setup | AUTHORED / PARTIAL; CI pending |
| ADM-006-26 | Browser/API acceptance scenarios | 14,25 | Scenario-level assertions and reports, no required skips | AUTHORED / PARTIAL; CI pending |
| ADM-006-27 | Fix actual integration defects | 18–26 | Root cause, regression test and verification for each blocker | OPEN |
| ADM-006-28 | PG18 and browser CI | 08,26 | New local-only job, existing PG17/financial suites retained | AUTHORED / PARTIAL; CI pending |
| ADM-006-29 | Runbook and acceptance documentation | 05,26 | Commands tested, current auth and npm ci, evidence documented | AUTHORED / PARTIAL; CI pending |
| ADM-006-30 | Final validation and merge | 27–29 | All applicable CI passes, acceptance evidence, both trackers reconciled | OPEN |

Initial local harness authored: PG18 Compose, separate restricted login, synthetic staff/KYC/Broker/listing fixtures, signed HTTPS JWT service and six browser scenarios. PG18 and browser CI pending. Remaining scenarios, actual decisions, persistence, full negative tokens, multi-shipment and recovery coverage must be completed. No staging acceptance. No parent completion.

Browser installation failure on initial head: runner OS incompatible; browser job pinned to Ubuntu 24.04. Added actual migration-owner startup rejection, exact SQLSTATE permission-denial assertion, expanded token negative cases and persisted assignment/KYC return assertions. CI pending.
