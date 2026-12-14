# Accelerated Investor Cycle A02 — Banking, funding and withdrawals

Baseline: `10363c478b0dd785a2b9127741aeb5f219bfac00` (PR #137 merged). Independent of A01 / draft #135. Source: Issue #93 and the completion plan (B04-01–14, B05-01–20, B08-01–16), ADR 0025, MANUAL_BANK_TASKS.md, migration 152–161, and existing wallet and withdrawal contracts.

## Scope reconciliation (initial, not acceptance)

| Scope | Evidence / disposition |
|---|---|
| B04-01–07, B04-09–12, B04-14 | Main has party bank list/add/remove and staff verify/reject endpoints and Investor screens from #133; bank proof, encrypted identifiers and version checks exist. Country-specific validation beyond existing country controls, default mutation, full history, return workflow and onboarding integration require contract/policy reconciliation. |
| B04-08, B04-13 | Default flag and paginated verified options from #109; distinguish full account register from eligible options; no new default mutation inferred. |
| B05-01, B05-09–12, B05-17–20 | ADR 0025 approves interim manual USD bank operating model; #133 and #137 provide independent staff recording/approval, ledger credit/reversal, outbox, history overlay and reconciliation. No real-money authorization or payment initiation from Investor. |
| B05-02–08, B05-13–16, B05-19 | External gateway remains unselected; preserve existing verifier/lookup diagnostics and unresolved provider-specific policy. Manual history is not external finality evidence. |
| B08-01–16 | Existing reviewed version-pinned withdrawal, durable same-key recovery, holds and staff manual claim/send/confirmation/failure in #133/#137. External payout provider, fee and cancellation rules, definitive uncertain-result recovery and investor receipt/status completeness require further reconciliation. No client payout or hold release added. |
| INV-11/12/13; DEF-11, GAP-040–059, DEP-09 | Preserve all source IDs and outstanding UAT; statement and wallet refresh must remain authoritative. |

## First non-overlapping implementation

Migration 156 orders owned top-up history by descending created_at and UUID. The client previously checked cursor identity and duplicates but could accept a newer, non-overlapping continuation or an unordered page. Validate date parsing, chronological order, exact timestamp ties and the cross-page boundary while retaining legacy bounded history, terminal empty pages, exact cents, reversal status and read-only behavior. Regression tests authored in top_up_history_test.dart. On web, do not infer UUID tie order from equal truncated DateTime values where raw timestamps differ.

PR #135 at inspection head ac39facefc0d91b9adea51658392c4374c10d0cd already modifies the bank/withdrawal UI, models, tests and top-up page, and canonical trackers. This candidate intentionally changes only the top-up history model, its dedicated tests and this separate scoped record. Coordinate overlapping files and canonical tracker updates before final acceptance; do not duplicate or overwrite #135. PR #131 financial outcome work stays separate.

## Acceptance / remaining

No tests or CI passes claimed yet. Draft development under CI Policy V2; exact-head selected build, mandatory checks and final synchronized all-platform acceptance required. MB-02 legal confirmation, MB-03 receiving account/operator assignment, MB-46 staging UAT, unresolved POL decisions, all 25 backend residuals, consolidated browser acceptance and closed financial gates preserved. No migration, deployment, merge or financial activation.

## Cycle 2 — wallet and receipt transport integrity

At prior exact HEAD fa77455360a488d520475660a9cc7e77d046fd77, native workflow 49179592293 gate job 151289125251 explicitly reported final acceptance DEFERRED in iteration mode (Web selected, Android/iOS skipped); no native compile failure and no rerun. Deal Broker 49179592318 passed not-applicable gate only. Investor 49179592311 was still running when inspected. Main unchanged, PR #135 head ded42856c788446510f3ef177a84a0ea74780859 now independently implements bank form validation, uncertain bank submission recovery, manual funding copy, payout/hold status presentation and retry guidance. Do not duplicate those changes.

A02 now rejects non-USD or negative spendable/withdrawal/compliance wallet projections at JSON parsing, following migration 004 account invariants, preserving large exact cent strings and signed journal rows. Both existing reviewed and legacy withdrawal POST handlers now set no-store before authorization/command execution; restricted HTTP regressions assert closed-gate responses and create/replay receipt headers while existing one-hold/balance assertions remain. No new endpoint, schema, permissions, gate or migration. Fresh applicable CI required.

Manual funding pending/rejected staff rows are not payment_requests until approval (153/158); migration 156 exposes posted request and reversal history only. Do not invent unverified external payment status or expose staff evidence; determine approved customer-visible pending/rejection projection and stable cursor identity before extension. Definitive outcome discovery remains coordinated with #131. No requirement closed on the basis of authored tests.

## Cycle 3 — customer withdrawal privacy and requirement-level reconciliation

Prior exact HEAD 6b4e224ed5a07ef5e99edfd5833a525a86b0f0ec: Investor 49179910629 job 151290400120 passed strict analysis and Flutter tests (including cursor and wallet invariants); Android 49179910611 job 151290133973 compiled debug and disposable signed release. Web/native final policy gates 151291075784/151293129805 explicitly DEFERRED (Android iteration); iOS and Web compilation not claimed. Backend 49179910613 and PG18 49179910607 each executed 246 tests, including restricted withdrawal HTTP; database 49179910622 passed all 16 jobs. The other seven applicable workflow conclusions were inspected; nine workflows succeeded in total, two intentional draft gate failures, browser deferrals retained. No reruns.

Customer withdrawal list previously returned raw finance/owner approver UUIDs and party ID from migration 055. Explicitly project only customer-safe owned request ID, exact amount, status, version, masked destination, creation time and hold status; staff list and existing SQL permissions unchanged. Restricted HTTP regression verifies exact customer keys, no-store, actor isolation and receipt/hold consistency. Investor and Deal Broker consumers do not use removed internal IDs. Top-up continuation now compares fractional microseconds when parsed times tie (including web truncation) and treats equivalent timezone representations as ties before UUID comparison. New tests unverified until fresh CI.

The following is an engineering reconciliation of every A02 requirement against the source at baseline plus the candidate. **Existing** means present in source, not complete release acceptance. **Partial** means a safe subset exists; **blocked** means an explicit policy, provider, or contract dependency remains. No canonical checkbox is closed.

| ID | Disposition | Evidence / remainder |
|---|---|---|
| B04-01 | Existing | Bank screen and profile route; #133, #135 UI hardening pending integration. |
| B04-02 | Existing | Owned add endpoint and form; proof and receipt checks; #135 candidate. |
| B04-03 | Partial | Holder, bank, country supported; branch not in current contract. |
| B04-04 | Existing | Encrypted account/IBAN, SWIFT validation; #135 form parity. |
| B04-05 | Partial | Country eligibility, generic IBAN/BIC checks; approved country-specific fields still needed. |
| B04-06 | Existing | Staff verification against owned proof; live evidence/eligibility UAT outstanding. |
| B04-07 | Existing | Authorized encrypted upload with scanner boundary; scanner/live security acceptance outstanding. |
| B04-08 | Partial | Default flag read; no approved default mutation contract. |
| B04-09 | Existing | Remove/add resets verification, open withdrawals prevent removal; no edit-in-place. |
| B04-10 | Existing | Staff bank.verify, reason/version, restricted endpoints; staging role verification. |
| B04-11 | Partial | Current status/reason; full review history absent. |
| B04-12 | Partial | Reject/resubmit pending; distinct return/correction state not specified. |
| B04-13 | Existing | Keyset own register and verified options; #109 and #133. |
| B04-14 | Partial | Wallet/withdrawal selection; registration integration requires approved workflow. |
| B05-01 | Existing | ADR 0025 interim manual USD bank; external provider not selected. |
| B05-02 | Partial | Verification/lookup ports; real adapter absent. |
| B05-03 | Partial | Exact-cent staff manual record; no customer initiation or gateway intent. |
| B05-04 | Blocked | MB-03 verified receiving accounts/instructions; no unverified details displayed. |
| B05-05 | Partial | Payment history refresh; pending manual records not customer-visible until approved. |
| B05-06 | Blocked | External provider/webhook transport not selected. |
| B05-07 | Partial | Verification boundary/replay diagnostics; provider signature acceptance outstanding. |
| B05-08 | Blocked | No authoritative provider selected. |
| B05-09 | Existing | Staff proof upload for manual route; not investor upload/confirmation. |
| B05-10 | Existing | Independent approval and owner threshold; #133/#137. |
| B05-11 | Existing | Atomic manual wallet credit, audit and outbox; ledger remains authoritative. |
| B05-12 | Existing | Manual shared reference registry, replay and re-credit fixes; gateway separate. |
| B05-13 | Partial | Manual replay protection and provider diagnostics; real event ordering pending. |
| B05-14 | Partial | Manual rejection/reversal and history guidance; customer pending/rejection and gateway cancellation absent. |
| B05-15 | Blocked | Actual USD amount received approved for manual route; mismatch/partial/excess gateway policy open. |
| B05-16 | Partial | Independently approved manual reversals; gateway refunds/chargebacks separate. |
| B05-17 | Partial | Daily bank reconciliation runbook and lifecycle diagnostics; operator/live report acceptance outstanding. |
| B05-18 | Partial | Owned history, exact-cent wallet statement and refresh; verified linked receipt absent. |
| B05-19 | Partial | Bounded provider lookup and diagnostics; actual provider/uncertain-result recovery absent. |
| B05-20 | Existing | Manual and existing payment gates disabled by default; legal and UAT requirements retained. |
| B08-01 | Existing | ADR 0025 interim manual payout; gateway not selected. |
| B08-02 | Blocked | External payout adapter/provider not approved. |
| B08-03 | Existing | Reviewed request binds encrypted destination and verified bank version. |
| B08-04 | Existing | Independent approval, manual claim/send/confirm; synthetic acceptance only. |
| B08-05 | Existing | Durable keys, external reference and replay controls; gateway separate. |
| B08-06 | Blocked | No provider status transport. |
| B08-07 | Partial | Durable same-key recovery; definitive read-only withdrawal outcome lookup absent. |
| B08-08 | Existing | Independent payout confirmation and consumed hold. |
| B08-09 | Existing | Confirmed failure/rejection releases hold; owner-only failure dismissal. |
| B08-10 | Partial | Existing authorized rejection and claim release; customer cancellation policy not approved. |
| B08-11 | Blocked | Payout fee handling not approved. |
| B08-12 | Partial | Manual reconciliation procedure and diagnostics; live bank evidence/acceptance outstanding. |
| B08-13 | Partial | Owned status/hold and masked receipt read; #135 improved presentation independently. |
| B08-14 | Partial | Request ID and recorded payout status; independently verified external receipt not exposed. |
| B08-15 | Partial | Immutable server audit and approval history; customer list intentionally excludes internal actor IDs. |
| B08-16 | Existing | Independent gates and restricted SQL; final engineering/browser/staging acceptance outstanding. |

Read-only withdrawal outcome lookup needs a dedicated actor/key/payload-bound SQL function: existing #131 outcome route is staff-only sales/overrun, not a withdrawal contract. No safe direct-table read shortcut or assumption that missing history means refusal. Migration reservation full scan attempted but tool call limit prevented completion; no new migration created. Coordinate exact reserved identity before implementing. Continue independent work; do not expose raw bank references, staff proofs or identities. All 50 requirements, POL decisions, 134 findings, 25 residuals and UAT retained.

## Cycle 4 — read-only withdrawal outcome recovery (B08-07)

Provisional migration 190 reservation recorded in PR #138 comment 7683008126. Main 10363c478 max 161; all eight other open PR file lists checked, #124 149/150/170 and #131 171–183, no 190. Historical #124 full 155-head audit comment 7680728463 observed no 166+ at its snapshot; current retained branch and managed applied-history recheck remains necessary before final integration. No existing migration changed. New SQL only reads the original active customer's exact actor/party/key/bank/version/amount and returns recorded receipt or unresolved; mismatch fails closed, no direct table grant or financial command, missing never implies refusal. Existing gate/replay unchanged.

Backend authenticated no-store POST /api/v1/me/withdrawals/outcome carries original key in header and original payload in body. Restricted HTTP regression checks disabled gate, exact receipt, missing/cross-actor identity, malformed/mismatched inputs, unchanged balance and one hold. Investor explicit Check recorded outcome action uses same account/origin lock, matches saved payload, fences session/access, never resubmits; only a matching recorded receipt can clear matching durable intent. Unresolved and errors retain intent. Typed parser rejects execution authorization and inconsistent responses. Separate tests cover closed-gate lookup and unresolved retention. The two UI/Cubit files also appear in #135, but new method/import/button are disjoint from its existing catch guidance/history changes; reconcile combined exact-head before merge. New API operation needs exact generated Admin declaration/drift evidence (not hand-authored). Prior HEAD 9bcf634d CI four workflows successful, seven running at inspection; no final acceptance claim. No live operation, policy change, unsupported requirement closure or other PR modification.

Cycle 4 correction: prior 9bcf634d Investor analyze job 151295408336 failed with unterminated fraction regex and duplicate suffix (20 diagnostics); nine other workflows passed including PG17/18 and API, iOS pending at inspection. Restored the intended microsecond comparator from the clean cycle-2 base with exact literal insertion. Inspection also caught the same string-replacement suffix defect in the newly added wallet route at b139999e; reconstructed from the previous clean wallet source using literal insertion, keeping all prior routes. These are implementation corrections, not CI-policy bypasses. Fresh verification required; no pass claimed.

## Cycle 5 — exact generated contract recovery

Exact HEAD 4217582d00c023664e820107c48bba2181ae266e: Investor 49182049792 job 151297264287 passed strict analysis and 258/258 tests including all three new outcome regressions; Android 49182049760 job 151297173419 debug and synthetic signed release compiled. Final aggregate gate jobs 151298015085/151299416064 explicitly DEFERRED; no Web/iOS compile at this head. PG17 49182049806/job 151297037316 and PG18 49182049937/job 151297038105 each 246/246, zero failed/skipped, restricted HTTP withdrawal outcome regression passed. Database, security, calculator, dependencies, adapters and Deal Broker workflows passed. API run 49182049842 job 151297037581 generation and 20/20 contract tests succeeded, mandatory checked-in declaration drift failed. Reconstructed precisely the 162 added lines from actual emitted diff against checked-in schema; resulting repository blob 11406fe6b6253f665c5891991f9783907e37004d matches the CI generated blob prefix 11406fe; 864742 bytes. Artifact ID 16704806644; archive not independently extracted. Exact declaration committed without bypassing drift; fresh verification required. Existing migration 190 remains provisional and no live action authorized.

## Cycle 6 — posted manual top-up receipt linkage (B05-18)

Prior exact HEAD d0f18ebfc443357af2ac8f385e982b6d8bbfe1d7: API 49183051051 mandatory exact declaration drift passed; Admin build 49183051056, dependency, adapter, security, calculator and Deal Broker workflows successful; remaining five workflows running/queued at inspection. Managed staging inventory inspected in cycle 5: 51 receipts ending 20261210053245; no 190 receipt. No live changes. Provisional 191 reservation comment 7683256326; all eight parallel open PR lists checked, #131 171–183, #124 149/150/170. Full retained inventory and current applied-history check still required.

Migration 191 replaces only the existing owned top-up history read, preserving payment identity, cursor and manual reversal overlay. Adds nullable posted credit/reversal journal UUIDs only when existing manual payment, exact amount/currency, party-owned wallet entries and posted journal identity agree; reversal must reference original journal and exact opposite amount. No bank reference, proof, staff identity, new table grant, posting, or gate change. Investor model validates reference consistency, history card displays selectable journal references, existing provider/legacy rows remain compatible with missing fields. Restricted HTTP regression checks actual posted credit/reversal statement linkage and cross-party denial; Flutter parsing regressions authored. Top-up page is also modified by #135 (different notice copy); reconcile before merge. Pending/rejected manual staff records remain outside payment history; ADR 0025 does not define preapproval customer projection. Do not expose staff evidence or invent payment requests. No final acceptance claimed for this candidate.

## Cycle 7 — confirmed payout history metadata (B08-14)

Exact prior HEAD 5f531bcfea9d281d09e1f59677aa243e65a02d4a: 10/12 workflows successful; Investor job 151301437128 strict analysis, 259/259 tests and actual Web release smoke compilation passed. Native iteration intentionally skipped Android/iOS, gate 151301549593 explicitly DEFERRED; final Web gate 151302576761 not accepted. PG17 49183331638/151301133844 and PG18 49183331602/151301133691 each 246/246, no skips or failures; actual restricted manual top-up credit/reversal ledger reference tests and Flutter parser regression passed. Exact API drift 49183331715, Admin build 49183331594, database and other applicable checks passed. No confirmed prior implementation failure.

Provisional 192 reservation comment 7683364644. Separate restricted customer history SQL returns the existing masked row and nullable confirmed payout metadata only if paid, consumed, exact amount/currency/party hold, independent recorded sender/confirmation, stored proof identity, posted payout journal and two matching external/hold entries all agree. Customer no-store GET uses this projection; staff list and its API declaration remain unchanged. Pending/failed rows have null confirmation metadata. No raw bank reference, proof content, approver identity, external finality assertion, financial execution or direct table grant. Investor model and history display validate and label the recorded journal and confirmation dates; external bank receipt remains distinct. Actual synthetic restricted HTTP and Flutter regression authored. PR #135 touches the same withdrawal model/page/tests for separate status guidance; reconcile before final integration. All reservations remain provisional pending full retained inventory and staging history. No policy inferred, no live operation or final acceptance claimed.

## Cycle 8 — bounded bank verification history (B04-11)

Prior exact HEAD b3a3f8ef4a7a44579177bcf94c8632ef697b480e: ten non-Investor/native workflows completed successfully, including PG17/PG18, API and database. Investor and native selected builds still running at inspection. Migration 193 provisional reservation comment 7683421442; #131 retains 171–183, #124 149/150/170. Replaces only owned active bank list read; adds latest 20 immutable lifecycle events per account, allowlisted action/version/timestamp only and explicit truncation marker. No raw audit identity/reasons, proof, bank numbers or new grant. Adds masked recent timeline in Investor screen, strict version/allowlist validation and backend reject/resubmit and cross-owner regressions. Older and inactive-account history remains a separate discovery dependency, not a full-history closure. #135 model/page overlaps require reconciliation. API generation must be exact; fresh CI pending. No default mutation or unapproved funding status projection inferred.

### Pending task register (after each run)

| IDs | Pending requirement |
|---|---|
| B04-03,05 | Branch/country-specific approved beneficiary fields and validation |
| B04-08 | Default beneficiary mutation/selection contract |
| B04-11 | Verify recent history candidate; older/inactive-account history discovery |
| B04-12,14 | Distinct return/correction contract and approved registration integration |
| B05-02,03,04,06,07,08,13,15,16,19 | External payment provider selection, adapter, intent/instructions, webhook/security/status, event ordering, mismatch/refund/chargeback and recovery policies |
| B05-05,14 | Approved customer projection of pending/rejected manual staff records; gateway cancellation policy |
| B05-09 | Investor-side evidence workflow, if approved; current staff proof path remains |
| B05-17 | Live operator reconciliation acceptance |
| B05-18 | Linked manual credit/reversal verified in draft; final acceptance; external receipt policy |
| B08-02,06,10,11 | Payout adapter/status provider, cancellation and fees |
| B08-07 | Read-only outcome recovery previously tested; final integration/acceptance |
| B08-12,13,14,15 | Live reconciliation, combined status UI, confirmed receipt candidate verification, customer-safe audit completeness |
| All 50 | Canonical reconciliation, full exact-head engineering, consolidated browser and staging UAT; MB-02/03/46, 134 findings and 25 residuals preserved |

## Cycle 9 — confirmed failure correction

Exact prior HEAD 407da70bfb450af413a4fc819c57648e55fd2b0d: PG17 job 151304220048 and PG18 job 151304219896 both failed applying migration 193, with unterminated SQL string. The insertion had accidentally expanded the JavaScript replacement suffix token in the regex and duplicated the original function tail. Reconstructed from the clean migration 152 source using literal callback insertion; verified exactly one function terminator and intact regex. Migration number unchanged; no live application. API contract job 151304220306 passed 20/20 contract tests but failed exact declaration drift; recovered all seven emitted addition lines and verified repository blob 2bd6c4474df4a56e38c6712f6b1572cf3fd2fe84 matches the generated prefix 2bd6c44. No hand-authored declaration or disabled check. All remaining A02 requirements from Cycle 8 unchanged; B04-11 and exact API drift require fresh acceptance. Prior full DB validation had eight failed jobs, eight successful; fresh full matrix required. Do not advance to additional feature changes until correction evidence is established. No unauthorized merge, migration, deployment or gate change.

## Cycle 10 — default beneficiary preference (B04-08)

Exact prior HEAD a88e048a9c1b870df8a4aa666200a86c16abd017: PG17 49184520872/job 151304932057 and PG18 49184520840/job 151304929141 each 246/246, including restricted bank lifecycle history, no failures/skips. DB matrix 49184520833 all 16/16 jobs passed. Exact API declaration 49184520830 and Admin, security, calculator, adapters, dependencies, Broker passed. Investor job 151305233677 strict analysis and test steps passed, selected Web compile still in progress at inspection. Native gate 151305280060 explicitly DEFERRED; no Android/iOS compilation at prior HEAD. Correction verified in backend/database/API.

B04-08 is explicitly required by canonical completion plan. Existing schema 002 supplies unique active default index, 148 exposes default flag in stable UUID pagination. Migration 194 provisionally reserved comment 7683547040; new party-locked, active/verified/eligible country-checked/version-checked preference-only command, idempotent when already default, no financial authorization, no destination-version bump (would invalidate already reviewed payouts), no automatic withdrawal. Latest successful explicit preference wins under serialized party lock. Separate audited preference event excluded from review timeline. List exposes boolean preference, Investor account screen explicitly sets/refreshes, withdrawal picker preselects unique visible preferred verified bank only when user has not selected another; review still mandatory, no fallback from stale explicit selection. Restricted HTTP tests include foreign/staff denial, stale/unverified, idempotency, concurrent switching and preserved destination version; Flutter options regression. Exact generated API declaration still needs fresh CI generation/drift. All overlapping files #135 require integration reconciliation; migration 190–194 provisional. No policy-dependent tasks closed. Pending register remains 30/50 until candidate tested; B04-08 moves from missing to implemented/verification pending, B04-11 bounded history backend verified, archive discovery outstanding. No live migration, merge, deployment or financial activation.

## Run 11 — default preference acceptance corrections

At exact HEAD d3c191dca136b75507a027ae7f87208f4ec3162c, PG17 workflow 49185064207 job 151306678115 and PG18 workflow 49185064066 job 151306677629 each passed 246/246, no failed/skipped tests, including the extended bank account preference and lifecycle regression. DB workflow 49185064116 passed 16/16. API job 151306677581 passed 20/20 contract tests, then mandatory declaration drift failed; reconstructed both exact emitted hunks (158 additions total), verified generated blob prefix d6b7e18 against repository blob d6b7e18ce3a5acbbd8afbc8767b67036f0afbd73 (870389 bytes), artifact 16706156169 not independently extracted. Investor job 151306782254 failed strict analysis on one curly_braces_in_flow_control_structures diagnostic at bank_accounts_cubit.dart:120:64; wrapped the guard in braces. No test bypass. Prior native jobs were in progress at inspection, no native result claimed. Fresh exact-head acceptance required. B04-08 backend verified, Flutter acceptance pending; B04-11 bounded history verified in prior run, older/inactive account history remains pending. The remaining 30/50 functional task register is unchanged pending client verification. No additional feature introduced during corrective run. No merge, live migration, deployment or financial activation.

## Run 12 — bank lifecycle archive (B04-11)

Exact prior HEAD 5cd35c6dbcecafcdb0387d64ccf4803d345bbb25: 10/12 workflows successful; Investor job 151307685841 passed strict analysis and 262/262 tests including preferred bank selection, iOS job 151307925873 compiled unsigned release. PG17 151307563012 and PG18 151307563422 each 246/246, DB 49185336877 16/16, API drift 49185336822 passed. Both final aggregate gates 151308462607 and 151309203251 explicitly DEFERRED; Android/Web not selected at this head. B04-08 draft engineering implementation verified; no canonical closure, final integration/UAT outstanding. Pending functional register reduced to 29/50 (B04 5, B05 15, B08 9). B04-11 archive candidate remains pending.

Migration 195 provisional reservation 7683709244. Owned, allowlisted paginated lifecycle event projection including inactive accounts, chronological cursor bound to owned valid event, current masked labels explicitly not historical snapshots. No staff actor/reason/evidence or financial action. New authenticated no-store GET, Investor read-only on-demand history panel and strict cursor/identity/masking parser. Restricted HTTP regression includes removed account, foreign cursor and page overlap, synthetic archive fixtures; Flutter parser regression authored. Exact API generation pending; full retained and applied history reconciliation, combined #135 acceptance and all release gates outstanding. Preserve 134 findings, 25 residuals and financial safeguards. No unauthorized merge, deployment or live migration.

Run 12 source verification correction: archive fixture copies both encrypted account number and IBAN columns because the source test account is IBAN-only and migration 002 requires at least one encrypted identifier. Corrected before claiming CI evidence. This affects synthetic tests only, not the customer projection or any live data.

## Run 13 — bank archive generated contract correction

At exact prior HEAD 6f5cb29ae99689d9d60a900766c44ae5714f927b, database validation 49186209096 passed all 16/16 jobs, PG18 49186209120 passed, Admin, Broker, security, calculator, dependencies and adapters passed. API generation job 151310387184 passed 20/20 contract tests, then failed mandatory checked-in declarations. Recovered exact emitted hunk (158 additions), checked blob 42a6810e9b7a0d597bb3e2b3343ace1a5ca6d6af (875818 bytes) matches generated prefix 42a6810; artifact 16706063164 not independently extracted. Backend PG17, Investor and native checks still running at inspection. No implementation acceptance inferred from generated declaration or partial CI. B04-11 remains pending until archive regression and client verification complete; pending register remains B04 5, B05 15, B08 9, 29/50 overall. B08-15 canonical requirement is complete financial approval audit history; assess existing immutable server and staff approval evidence before any new customer-facing projection. No further functional changes during corrective run. All reservations and financial safeguards preserved. No merge, live migration, deployment or financial activation.

## Run 15 — B04 group continuation

Exact prior HEAD 6dceb6a5b814f016480d6430eb1204c19280b764: 263/263 Flutter tests, strict analysis, both PostgreSQL integrations 246/246 each, 16/16 database jobs, exact API drift and unsigned iOS release compilation passed. Final aggregate platform acceptance deferred in draft. B04-11 implementation verified in comment 7683822717; 28/50 pending (B04 4, B05 15, B08 9).

Migration 196 provisional reservation 7683869046. B04-03 optional descriptive branch capture in Investor form and owned bank list; finance detail displays branch before verification. Extended restricted SQL uses same ownership, eligibility, proof, fingerprint and versioned submission rules; branch participates in pending replay equality and rejected/removed resubmission resets verification. Legacy 11-argument SQL signature retained for compatibility. HTTP IBAN jurisdiction must match selected active country, with existing mod-97, account number and BIC checks retained (B04-05 partial; country-specific local field rules not invented). B04-12 explicit rejection correction guidance via existing submit-and-reverify path; distinct returned status still requires approved transition rules. B04-14 post-KYC status screen link only when current access allows wallet commands; registration does not bypass identity approval. All candidate changes require exact API generation, fresh CI, integration with #135, retained branch and applied-history checks. Preserve closed gates, original branches and all residuals. No canonical checkbox closure until evidence; B04 pending register remains 4 until verification. No merge/deployment/live migration/financial activation.

## Run 16 — B04 branch/country verification and focused onboarding regressions

Exact previous HEAD 4e570e40098d8a026b3ff4d0935b842cae8a904f: PG17 job 151313639643 and PG18 job 151313639827 each passed 246/246 including bank branch persistence, changed-branch replay rejection, resubmission and IBAN jurisdiction mismatch. DB 49187221709 passed 16/16; Investor 151313713421 passed strict analysis, 263/263 tests and actual Web smoke compilation. Admin build passed. API job 151313639569 passed 20/20 then failed declaration drift. Recovered exact three generated additions, blob 131e6fa8d3bcdcb3d8f7e74d827362cf3f255835 matches CI prefix 131e6fa (artifact 16706861468 not independently extracted). Aggregate Web/native gates explicitly DEFERRED; native builds not selected. Added focused Flutter regressions for post-KYC bank setup navigation, pending KYC denial, optional branch payload/parsing and jurisdiction rejection messaging. No country-specific routing policy or returned-account transitions invented. B04-03 backend verified, targeted client acceptance pending; B04-14 post-KYC navigation regression pending, funding integration remains dependent on B05. B04-05 local field rules and B04-12 distinct returned status remain policy-dependent. Pending scoped register stays B04 4, B05 15, B08 9 = 28/50 until targeted tests pass. No canonical closure. Preserve all reservation, integration, final acceptance and release gates. No merge, live migration, deployment or financial activation.

## Run 18 — B04 funding and withdrawal navigation

Prior exact HEAD 7b7c3467d022634bbc06c1129d16b801c74f1cb0: Investor job 151315692413 passed strict analysis and 267/267 tests, including all four focused B04 regressions. Both PostgreSQL jobs 151315615889 and 151315616043 passed 246/246, DB 49187824335 passed 16/16 and exact contract 49187824317 passed. Ten non-Investor/native workflows successful. Android 151315696897 debug compilation passed; synthetic release still running when last inspected; not accepted as full native result. Web final gate deliberately deferred. B04-03 draft implementation verified (comment 7684028097).

B04-14 policy-independent integration: payment history screen now links to the existing authorized bank management route and accurately states the accepted ADR 0025 own-name payer rule, without publishing bank details or offering payment initiation. Withdrawal form with no eligible bank now offers the same direct recovery navigation even while the financial gate is closed; existing saved-intent/receipt branches remain separate, access guard remains and no hold/payment command is dispatched. Added two focused widget regressions. No new API, migration, financial eligibility rule or provider. Preserve #135 manual-bank notice, validation and recovery changes during final integration. Reviewed issue #136 decisions and Issue #93 comments; no approved comprehensive local routing matrix or distinct returned-bank transition recovered. B04-05/12 remain policy-dependent; B04-14 has new navigation awaiting verification, actual funding linkage and onboarding timing remain dependent. Pending register remains 27/50 (B04 3, B05 15, B08 9). All final acceptance gates and provisional migration reservations remain outstanding. No merge, deployment, live migration or financial activation.

## Run 20 — owner-approved D01–D04

Approval recorded in PR comment 7684219737. Prior exact HEAD 264042c998fb51f85e11b97dba006081ec9ad3dd: 269 Flutter tests, strict analysis, 246/246 both PG versions, 16/16 database jobs, API drift and unsigned iOS compile passed. Draft final gate deferred. D01 initial maintained national IBAN formats (AE, GB, DE, SA, BH, QA, KW, OM), generic structural validation + existing owned clean proof and human verification for unsupported/local formats; no automated proof of ownership. Source: SWIFT registry release 103 September 2026, https://ibanformat.com/iban-length-by-country/ and https://centralbank.ae/en/our-operations/payments-and-settlements/regulations-and-standards/iban/. No new country eligibility policy. D02 migration 197 returned lifecycle, separate staff action, fresh proof version for returned correction or rejected new submission, stable bank identity with incremented unverified revision (existing unique party/fingerprint preserved), history and queue, Investor/Admin/Broker compatibility. Rejected/returned never eligible for withdrawals; existing active/KYC/ownership/version/financial gates retained. D03 approved post-KYC onboarding and verified beneficiary mandatory for withdrawals; existing navigation/route/withdrawal contracts verified at prior head. D04 independent own-name manual proof confirmation remains sufficient, no mandatory registered payer bank link or new financial authorization. B04-14 approved scope implemented at previous head; B04-05/12 candidate verification pending. New country rules initial subset, not exhaustive routing directory. Exact API regeneration, parallel PR reconciliation, migration audit and final acceptance outstanding. No live migration, deployment, merge or financial activation.

Run 20 source review found the multiline Flutter event allowlist had not picked up the return event. Corrected the allowlist and added a focused returned-account parsing regression before final acceptance. Scoped pending register now B04-05 and B04-12 verification pending; B04-14 approved policy and existing verified implementation reconciled. A02 26/50 pending (B04 2, B05 15, B08 9). Canonical closure remains pending final integration.
