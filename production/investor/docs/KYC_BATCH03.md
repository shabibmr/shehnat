# Investor Batch 03 — registration, KYC and legal agreements

Issue #93 B03-01–23; reviewed against main `3bf2e857146f935d00766d9fcfb42ab4223ac6c3`. Engineering evidence only; not staging UAT. No policy approval inferred. All 134 findings and 25 backend residuals retained; no migration changes. POL-02 and POL-03 remain unchecked.

## Reconciliation
- Merged KYC access c9689bc45e664150ea2fa5b98797fb47e10cd71f, registration 502687d142f7c06732e1059dbd20136dcd2bf5b0 and profile e3c0b19b556dbd55c82f5e287b8482f0a20dd8d5 are ancestors (0 ahead of audited main a06fdf91749df32a6518dd8eb0b564cb13cc2bbc).
- Retained BE-04 8caa98a5ca3c4052fe07460540c61654ab626a4f (2 ahead) and registration lifecycle c8f4992e340bcfaeea7c0a6e62126cc05c896472 (5 ahead) use historical migration reservations. Current 041, 048, 058 and 069 plus merged routes incorporate corresponding functionality; no blind cherry-pick or migration renumbering.
- Admin #100 head 265e12124b4c968b586555130f84badbf32bb601 changes only Admin scoped tracker; maker-checker, compliance validity and AML/trading policy tracked separately. No Admin or backend modifications. Main advanced four Admin documentation paths before branch creation; no overlap.
- PROFILE_CONSENT.md documents current English terms/privacy and atomic consent, says confirm convention and publish approved content. BATCH-2-LEGAL-LIFECYCLE.md retains BE-CS-R1/R2/R3. Issue #93 POL-02/03 remain unchecked, no approval comments. No new legal text, eligibility criteria or signature policy.

| Task | Disposition | Evidence and residual |
|---|---|---|
| B03-01 | Partial | Country metadata/active-country validation exists; approved country-specific policy/rules absent. |
| B03-02 | Partial | Current backend enum passport, national ID, driving licence, residence permit; jurisdiction selection requires POL-02. |
| B03-03 | Policy/contract blocked | No approved issue/expiry/issuing-country contract. |
| B03-04 | Partial | Two distinct clean owned photo ID/address versions; front/back and variable required evidence need policy/backend contract. |
| B03-05 | Partial | Residential address and scanned proof; country-specific address verification needs POL-02. |
| B03-06 | Policy blocked | Occupation exists; employment/employer/business additions need approved data minimization. |
| B03-07 | Policy blocked | Source of funds exists; income and experience need POL-02. |
| B03-08 | Policy blocked | Suitability criteria and collection need approved scope. |
| B03-09 | Candidate | Frozen validated review, explicit confirm; no post before confirm; refresh/edit invalidates review. Late upload, recovery, and re-review cannot replace reviewed or confirmed evidence. The same application revision keeps unsaved in-memory edits; a changed revision reloads the owned profile. Browser UAT pending. |
| B03-10 | Partial | Existing own application, profile and scanned evidence recovery. Server newest-first history is kept, one unresolved identity application is preferred, and duplicate or contradictory unresolved history fails closed. A read at or behind an acknowledged submission cannot reopen that draft; a later returned revision can, with consent cleared. Recovered evidence is kept only when its version is unique and its type still matches. Unsaved form text is not stored locally. Live UAT pending. |
| B03-11 | Policy blocked | Renewal/expiry lifecycle requires policy and backend contract. |
| B03-12 | Policy blocked | Existing financial access restrictions; expiry reminders and authorized transition depend on POL-02. |
| B03-13 | Dependency | Batch 04 and approved bank/onboarding policy. |
| B03-14 | Candidate partial | Returned reason and correction supported; own participant-visible review comments now integrated via migration 138 and existing GET /applications/:id/comments. Structured additional document requests need contract. |
| B03-15 | Partial | Own application state, version/revision and owner reopen. Terminal history stays in the server's newest-first order. Full history and the approved correction contract remain pending. |
| B03-16 | Partial | Operator legal lifecycle migration 136, effective revision APIs; approved publication authority/content and admin HTTP residual. |
| B03-17 | Policy blocked | Separate investor agreement not approved under POL-03. |
| B03-18 | Policy blocked | Existing affirmative terms/privacy consent; signature/evidence mechanism not approved. |
| B03-19 | Existing reviewed | 048 atomic user_consents and audit; 132/134 generic content hash and actor-bound receipts; live UAT pending. |
| B03-20 | Candidate partial | Own GET /me/consents history (135), exact revision/hash/time and cursor. Historical document body endpoint absent; do not substitute current text. |
| B03-21 | Partial | Current terms exact IDs, stale legal version rejected; new review invalidated on reload; separate reacceptance policy pending. |
| B03-22 | Partial | Scanner, AES-GCM, secure storage, owned evidence, authorized download; configured scanner/storage/KMS and live acceptance pending. |
| B03-23 | Admin dependency | Existing maker-checker/assigned review and mandatory compliance checks; Admin #100, approved rules and staging UAT pending. |

## Candidate tests and safeguards
KYC review does not submit; immutable review fields, edit/cancel/refresh invalidation, required evidence/consent and session generation fence. Own consent receipt pagination validates UUIDs, hash, revision, time and strict descending cursor; no mutation. Existing backend remains authority; no policy or financial gate changes. New tests plus prior suite require exact-head CI. Mandatory browser acceptance, staging UAT, provider and operator acceptance retained.

B03-14 follow-up: read-only comments use the current owned application ID, 50-row descending UUID cursor, participant-only strict projection, session checks before and after the network request, and reset on application/version change. No posting or document-request mutation. Malformed pages are not appended; ownership/session denial removes previous results. Six targeted regressions require fresh CI. Prior corrected head 3b002e806858b67a4cfae515072f565dee97c706 passed 196 tests and web/Android/iOS smoke in 49013612547/49013612502.

### Cycle 11 candidate — REG-04/10/11

B03-04/09/10/15: serialize file selection and preparation, validate file type/name/length before read and reject changed bytes; require unchanged session and KYC state before dispatch. While preparing, disable form mutations, review and refresh. Bloc rejects late upload/recovery/re-review events against reviewed or confirmed application. After validated atomic submit receipt, expose application reference and acknowledged version (existing repository verifies application ID, submitted status and version+1); no submission timestamp invented or approval inferred. One regression authored. POL-02/03, configurable issue/expiry fields, scanner/storage, registration bank contract and live UAT remain open.


### Accelerated A01 — KYC recovery checkpoint

B03-04/09/10/15/21, REG-04/10/11, GAP-018: retain selected evidence after refresh only when its version is unique and its document type still matches; use the fresh server-listed metadata. Unconfirmed uploads require authoritative refresh before retry and clear consent; consent changes require an editable application. Failed refresh preserves an already validated submission acknowledgement without implying approval. Three regression cases authored in test/kyc_bloc_test.dart; fresh exact-head CI required. No policy, backend contract, migration, financial gate or release acceptance change. POL-01/02/03, live provider/scanner, Admin review and staging acceptance remain open. All existing IDs and classifications retained.


### Accelerated A01 — authentication intent isolation

B02-12/13/15/17/19, B03-10, DEF-13/GAP-008, AUTH-03/REG-01: bind queued registration to the exact eligible UI state and identity generation observed on submission; reject stale intent after restore or session change before any registration command. Always clear queued intent on handler exit, including logout/revocation early returns. Coalesce concurrent Google sign-in requests and reject interactive dispatch while logout is pending. Two regression cases authored in test/auth_bloc_test.dart. Prior d4505347 Demo run 49177348540 passed; strict analysis failure already corrected; iOS selected compilation ongoing at inspection. Fresh exact-head acceptance required. No new provider, policy, contract, migration or financial behavior; existing findings classifications and staging gates retained.


A01 revision-bound correction form (B03-09/10/15; REG-02/10/12; GAP-018): same application revision preserves unsaved in-memory edits across refresh; changed application identity/version/status clears obsolete form values and resets dropdown state from the owned server profile. Widget regression authored for same-version and changed-version refresh. No persistent local KYC data, policy or contract change. Exact-head acceptance pending.


A01 authoritative KYC recovery (B03-09/10/15, REG-10/11/12, GAP-018): preserve server newest-first terminal history from migration 043, prefer the single unresolved identity application under migration 041, fail closed on contradictory unresolved/duplicate IDs, and reject reads behind a confirmed submission receipt. A genuinely newer returned revision can resume corrections with fresh consent. Three regressions authored; exact-head execution pending. No new business policy, endpoint, migration or financial activation.


### A01 exact-head engineering evidence — ac39face

Investor run 49178298481/job 151284907099: strict analysis passed, 282/283 tests passed, all nine new A01 auth/KYC regressions individually passed (two auth, seven KYC). The sole failure is participation_test.dart:201 expecting the obsolete wallet pagination notice 'Unable to load older records'; runtime deliberately uses 'Unable to load more records' because reference ordering is not chronological. Correct assertion and additionally check retained posted row, exact cursor on failure/retry and cleared error. No production behavior or financial safeguards changed. Demo 49178298486/job 151284857864 passed; Deal Broker 49178298517 succeeded with non-applicable app builds; Android/iOS on 49178298530 pending at inspection. Full suite/Web and exact-head native verification remain open. Findings classifications unchanged; no skipped checks treated as passes.

A01 residual classification: B03-01–08,11–12 require approved jurisdiction/expiry/suitability rules and contracts (POL-02); B03-13 depends on approved registration/banking integration; B03-14 structured requests and B03-15 complete history remain dependency-limited; B03-16–18/20–21 require approved publication, signature/reacceptance rules and historical content contract (POL-03). B03-09/10 and existing receipt/consent paths have scoped regression evidence; B03-22/23 require configured scanner/storage and Admin maker-checker/live UAT. Do not infer approvals or mark all batch tasks complete.

## New regression evidence (pending exact-head CI)

- One unresolved identity application is preferred and terminal history keeps `own_registration_states` newest-first order. Two unresolved applications, or a duplicate id, fail closed.
- A refresh at or behind an acknowledged submission does not reopen that draft. A later returned revision can be edited, and prior consent is cleared.
- Refresh drops recovered evidence whose version is duplicated or whose document type no longer matches. An unconfirmed upload requires refresh before another upload, and that refresh can restore unique matching evidence.
- A failed refresh keeps the local submission acknowledgement. It does not mean the application is approved.
- Late upload, recovery, and review events do not replace evidence behind a review or a confirmed submission.
- The same application revision keeps unsaved personal-detail edits. A changed revision replaces them from the owned profile.

POL-02 still blocks country-specific rules, jurisdiction document sets, issue and expiry dates, address-rule configuration, expiry reminders, employment, income, and suitability. POL-03 still blocks published legal terms, a separate investor agreement, and reacceptance. B03-13 waits on Batch 04. Configured scanner, storage, and maker-checker UAT stay open. No deployment.
