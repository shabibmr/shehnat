# UAT scenarios: Admin — final integration and release acceptance

Run these in **staging** with synthetic people and companies only, never real money or real identity documents. This plan is not authorization to deploy, provision accounts, apply migrations, change provider settings or activate financial commands. Follow [staging rollout](../../staging/STAGING_ROLLOUT.md), [CI Policy V2](../../../docs/development/CI_POLICY_V2.md), and the [completion plan](../COMPLETION_PLAN.md). Resolve Group 03 deployment prerequisites, record exact deployed revision and verify closed financial gates before approved staging actions. Do not run disposable database smoke fixtures on staging.

For each scenario, record exact commit/artifact, environment, synthetic fixture ID, actor/role, expected and actual result, tester, date, sanitized request ID or evidence reference, and status (Not run / Pass / Fail / Blocked). Status values on screen are always words. All scenarios start **Not run** for the final release candidate. Historical **(blocked)** labels preserve original dependencies; reconcile them against the canonical trackers and exact candidate before execution. A merged implementation is not a staging pass.

## A. Sign-in and session

| # | Steps | Expected |
| --- | --- | --- |
| A1 | After separately authorized Firebase Identity Platform setup, verified synthetic staff provisioning and owner recovery, sign in using Google and enrolled TOTP with `REQUIRE_STAFF_MFA=true`. Verify enrollment, invalid code, challenge and recovery separately. | Only an active authorized staff identity with valid MFA reaches the review queue; invalid codes and unenrolled/single-factor access cannot reach staff APIs. Record actual browser and API evidence. |
| A2 | Sign in with an investor (non-staff) account. | The Admin refuses: "This account is not a staff account." |
| A3 | Open a KYC review and enter a synthetic decision reason. Test on-demand Firebase token refresh at the 10-minute threshold; independently test actual session denial using stale/expired genuine tokens and authorized synthetic staff suspension/role revocation. Test provider refresh-token revocation separately. | Valid refreshed same-identity session continues; stale (>15 minutes)/expired tokens are refused. When the application receives an unauthorized response, it invalidates API state and returns to sign-in; after eligible same-staff sign-in, verify same-page draft recovery. Different staff must not see the previous draft or data. Merely waiting 15 minutes is not proof of expiry because the client refreshes. Provider revocation alone is not guaranteed to invalidate an already-issued valid JWT within its 900-second age window. Record separate browser and genuine-token probe evidence; never modify JWT claims. |
| A4 | Sign out and sign in again. | Unsent drafts are gone. |
| A5 | Open a review link directly while signed out. | After eligible sign-in, that review opens, not the queue, subject to server authorization. |
| A6 | Use independently verified synthetic Google-only staff, TOTP staff and customer identities with the approved `synthetic-uat.mjs mfa` probe; separately run `synthetic-uat.mjs session` for genuine fresh/stale/expired tokens. | Single-factor staff and customer staff-API requests are denied; authorized TOTP staff is accepted; genuine token-age checks behave as specified. Probe evidence does not replace browser enrollment, recovery, role/session or cross-account tests. Tokens are supplied securely through environment variables and never recorded. |

## B. Review queue

| # | Steps | Expected |
| --- | --- | --- |
| B1 | Assign an unassigned item to yourself. | "Assigned to" shows **You**; **Open review** appears. |
| B2 | Two reviewers click **Assign to me** on the same item at once. | One succeeds. The other sees "Someone else changed this record. Reload and try again." |
| B3 | Unassign. | The item shows **Unassigned** again. |
| B4 | **(blocked)** Assign to another active reviewer. | That reviewer sees it as theirs. |

## C. Investor KYC

| # | Steps | Expected |
| --- | --- | --- |
| C1 | Synthetic investor registers and submits KYC; reviewer opens it. | Details show countries by name; both documents open. |
| C2 | Record identity, address and sanctions checks. | Each appears in the checks table with result and time. |
| C3 | Approve through the authorized reviewer workflow. | The item leaves the queue and approved eligibility is reflected. Investment execution remains independently gated; do not enable financial commands to demonstrate KYC approval. |
| C4 | **(blocked)** Return with a reason; investor fixes and resubmits. | The application is back in the queue, unassigned, with its earlier return in history. |
| C5 | **(blocked)** Reject. | The Final warning is shown before confirming; the investor cannot resubmit. |
| C6 | **(blocked)** Owner reopens the rejected registration with a reason. | It returns to review. A reviewer cannot reopen it. |
| C7 | Try to open a document of a registration you are not assigned to. | Access is refused and no file is shown. |

## D. Deal Broker registration

| # | Steps | Expected |
| --- | --- | --- |
| D1 | Synthetic company Deal Broker submits; reviewer opens it. | Trading name, country by name, registration number, activities, experience and previous shipments are shown. The trading profile downloads. |
| D2 | Individual trader (no registration number). | Shows "Not given (individual trader)". |
| D3 | **(blocked)** Reviewer approves with the default exposure limit filled in. | Approved without an owner step; the Deal Broker can list. |
| D4 | Enter an exposure limit with 3 decimals. | The field shows an error and it is not sent. |
| D5 | **(blocked)** Owner changes a Deal Broker's exposure limit. | A reviewer cannot change it. |

## E. Listing review

| # | Steps | Expected |
| --- | --- | --- |
| E1 | Open a submitted Listing. | Terms, parties, totals and each Shipment's Step plan are shown. A plan total that differs from the funding target is flagged. |
| E2 | Approve without a market assessment. | Refused with a plain-language message. |
| E3 | Record an acceptable market assessment, then approve. | Approved; escrow is created; the Listing awaits the Deal Broker deposit. |
| E4 | **(blocked)** Return; Deal Broker edits and resubmits. | Back in review with a new revision. |
| E5 | **(blocked)** Reject. | Final; the Deal Broker must create a new Listing. |

## F. Shareholder Listing **(blocked)**

| # | Steps | Expected |
| --- | --- | --- |
| F1 | Owner marks an approved investor as a Shareholder. | Recorded in the audit log. |
| F2 | During a Listing review, record that the Buyer is that Shareholder. | The review shows "Shareholder Listing". |
| F3 | **Policy-gated:** evaluate the historical proposed Deposit waiver and stand-in contribution (20%) scenario only against an explicitly approved pinned rule in an authorized disposable/sandbox context. Do not activate financial gates on staging. | Approved waiver and stand-in treatment must match the signed rule and exact-cent journal evidence; absent approval, verify refusal/no posting and retain the positive execution scenario as Blocked. The historical percentage is not a new approval. |
| F4 | Investors view the Listing. | They see "Shareholder Listing" and "deposit waived", but not which Shareholder. |
| F5 | Try a Deposit waiver when the Buyer is not a Shareholder. | Refused. |

## G. Settings and access

| # | Steps | Expected |
| --- | --- | --- |
| G1 | Staff without `settings.manage`. | No Settings link; the settings URL shows an access error. |
| G2 | Owner opens Settings. | Settings grouped by category, read-only. |
| G3 | **(blocked)** Owner edits blocked countries, prohibited goods, categories and the default exposure limit. | Each change is audited; a blocked country is refused at the next submission. |

## H. Accessibility and browsers

| # | Steps | Expected |
| --- | --- | --- |
| H1 | Use every screen with the keyboard only. | Every action is reachable; focus is visible; opening a page puts focus on its heading. |
| H2 | Screen reader (NVDA or VoiceOver) on the queue and a review. | Buttons name their item ("Open review: Identity KYC 0190a…"); field errors are read with the field. |
| H3 | Repeat B1, C1 and E1 in current Chrome, Edge, Safari and Firefox. | Same result. |

## Final integration supplements (REL-05–08)

| ID | Scope | Required evidence |
| --- | --- | --- |
| I1 | Evidence privacy and infrastructure | Trusted HTTPS/HSTS/CSP, restricted DB identity and denied raw writes, private encrypted storage, genuine clean/EICAR scanner and fail-closed behavior, no real files. |
| I2 | Cross-app lifecycle | Synthetic registration, KYC, Broker onboarding, revised terms, listing approval, verified beneficiary, shipment assignments, steps/amendments, expenses, sales and authorized receipt views. Include stale/foreign actor and concurrent-command denials. |
| I3 | Financial integrity | Independently approved synthetic/disposable fixtures only: exact integer cents, immutable receipts, maker-checker, duplicate/concurrent commands, source refunds, verified beneficiary and payout/settlement diagnostic reconciliation. Keep positive execution blocked until approved policy and separate authorization; record denial and unchanged balances/journals for closed gates. |
| I4 | Audit and notification | Four Group 09 browser cases: applied filters and metadata-only export; recovery and scoped responsive layout; pending export during staff replacement; persistent read feedback and recipient switch. Preserve owner-only bounded export and recipient isolation. |
| I5 | Rendering and compatibility | Exact final candidate real-stack, Admin and Investor browser suites, plus supported Chrome/Edge/Safari/Firefox, 320/360/768/1024/1440 CSS widths, keyboard, focus, contrast and assistive-technology evidence. Deferred/skipped tests are not passes. |
| I6 | Recovery and rollback | Confirm previous compatible release artifacts, verified backup/restore (database and encrypted evidence/key), exact schema compatibility, incident ownership and post-restore ledger/security checks in authorized isolated environment. No automatic destructive rollback or reversal of applied financial migrations. |

## Release evidence and rollback register (REL-09–10)

Record, do not assume, the following before acceptance. See [staging rollout](../../staging/STAGING_ROLLOUT.md), [migration identities](../../../database/MIGRATION_IDENTITIES.md), and [backend rollback and telemetry](../../../docs/production/BE-28-ROLLBACK-AND-LOCAL-TELEMETRY.md). The current working coordination register is [Issue #125](https://github.com/shabibmr/shehnat/issues/125).

| Evidence item | Exact evidence / owner | Status |
| --- | --- | --- |
| Final main SHA, artifact digests and authorized scope | Pending | Not verified |
| Exact CI, actual platform builds and browser checkpoint | Pending | Not verified |
| Applied full filenames/checksums, 000 bootstrap, both 052 identities, operator/seed records, reserved migrations | Pending | Operator blocked |
| Backup and isolated recovery proof; previous compatible binary and schema assessment | Pending | Operator blocked |
| Secrets management, TLS, restricted roles, scanner, health/readiness and monitoring | Pending | Operator blocked |
| Closed financial flags and pre/post ledger reconciliation | Pending | Not verified |
| Incident commander, escalation and stop/rollback decision | Pending | Owner assignment required |

Rollback must stop further release activity if schema compatibility, artifact identity or reconciliation cannot be established. Obtain separate approval for any live recovery or forward fix; never replay or renumber applied migrations. After an authorized rollback/recovery, record actual deployed revision, health/readiness, session and role isolation, evidence scanning, workers and journal reconciliation. Never store secrets, ID tokens, recovery codes or private evidence in this register.

## Sign-off

Original sign-off roles retained. Additional approval entries are required for final release; names and signatures are deliberately blank. Engineering acceptance does not approve business scope, financial rules, compliance, Sharia, staging or production execution.

| Role | Name | Date | Signature |
| --- | --- | --- | --- |
| Owner | | | |
| Reviewer | | | |
| Business acceptance / release scope | | | |
| Financial policy | | | |
| Compliance | | | |
| Qualified Sharia review | | | |
| Security acceptance | | | |
| Staging UAT / operator | | | |
| Production release authorization | | | |

Separate financial activation authorization is required. No policy values or signed acceptance are asserted by this document.
