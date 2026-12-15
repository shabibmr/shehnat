# Investor Batch 02 — authentication and session security

Issue #93 B02-01–20. Reviewed against main `0be2f5ab36c241908fae6ffb8e8f771539ead5d6`. Scope is engineering evidence only; not staging UAT or release acceptance. No policy is inferred from a design proposal. All 134 findings remain intact. POL-01 still does not approve email, phone, OTP, password reset, transaction PIN, or biometrics.

## Existing policy and branch evidence

- [IAM functional specification](../../../docs/production/specifications/iam/FUNCTIONAL.md) requires active account, verified identity, rate limiting, role/eligibility checks and session revocation; recovery provider, MFA and persistence policy remain TBD. [Navigation specification](../../../docs/investor-app/navigation-and-screen-specification.md) describes email/mobile/password, OTP, PIN and optional biometrics, but does not resolve launch-method approval (POL-01).
- [Authentication UAT](AUTHENTICATION_UAT.md), [Firebase configuration](FIREBASE_CONFIGURATION.md), PR #56 and #61 document current Google provider engineering and outstanding configured-provider and device acceptance. No launch approval for additional methods was found in these reviewed records. Do not implement new credential methods, identity linking or financial reauthentication without approved scope and provider/security rules.
- Retained auth acceptance e5039bd97dc645d03e3c18030439bb668141ac3d, Firebase auth 56784136f4f79aefb7cb1086ca79aaa1350bdff4 and native readiness 73ff8f117a53e81b6098293036e492185dc21849 are ancestors of main (0 ahead). Retained test/auth-session-security 94765f577c0acb4c73a6aa686a06c1f624d52ede differs in Admin tests/client and backend auth test; current backend test retains signed JWT denial and adds identity-bound eligibility and JWKS failure/recovery. No blind merge or unrelated Admin changes.

## Requirements and evidence

| ID | Engineering disposition | Evidence / remaining acceptance |
|---|---|---|
| B02-01 | Existing reviewed | FirebaseSessionRepository, backend auth.ts verifies signature, issuer/audience, age, active account and staff/customer role. |
| B02-02 | Partial | Web Google popup, approved origin and Firebase preflight; configured provider and browser UAT W01–W12 pending. |
| B02-03 | Partial | Android package, signing enforcement and synthetic smoke merged; approved signer fingerprints, Firebase registration and physical device A01–A03 pending. |
| B02-04 | Partial | iOS bundle, client ID and callback verification merged; actual provider, signed device pending. |
| B02-05 | Blocked | Email/password POL-01 approval absent from reviewed records. |
| B02-06 | Blocked | Verified phone provider and approved scope required. |
| B02-07 | Blocked | OTP scope, expiry/resend/abuse policy and provider required. |
| B02-08 | Blocked | Approved recovery method and provider required. |
| B02-09 | Partial / blocked | Existing issuer+subject registration eligibility and duplicate-account protection; cross-provider linking requires approved verification and collision policy. |
| B02-10 | Blocked | Transaction PIN and financial reauthentication policy not approved. |
| B02-11 | Blocked | Native biometrics policy not approved; never replace server authorization. |
| B02-12 | Existing reviewed | token_refresh_test.dart, session_lifecycle_test.dart; live simultaneous requests beyond refresh threshold pending. |
| B02-13 | Partial | Observable identity changes and A-B-A fences; actual cross-tab UAT B01–B05 and unseen same-UID transitions pending. |
| B02-14 | Partial | Independent scoped clients; concurrent physical devices and approved provider session semantics pending. |
| B02-15 | Candidate improvement | Immediate definitive rejection fence in ApiClient/AuthBloc; old-account rejection cannot fence replacement. Backend active-account gate unchanged. |
| B02-16 | Partial | Scoped data retirement and logout recovery marker; no raw token logs; verify device/browser storage, dual-failure residual and cache clearance. Preserve account-scoped durable financial intents. |
| B02-17 | Existing reviewed / UAT pending | Restore validates identity, expired tokens rejected, persistent logout marker retries. Actual restart/expired-session UAT pending. |
| B02-18 | Partial | Backend global 100/min and registration 10/min, signed JWT denial and JWKS tests; full rate-limit/abuse and configured provider acceptance pending. |
| B02-19 | Existing reviewed | Registration-required and access restrictions, server permission and customer eligibility; pending/restricted deep-link and staging acceptance pending. |
| B02-20 | Existing reviewed | Late money success after definitive session rejection stays uncertain. A registration command queued against one `AuthRegistrationRequired` state cannot register after restore replaces that state. Browser and staging replay acceptance pending. |

## New regression evidence (pending exact-head CI)

- Definitive server rejection immediately retires established client, blocks subsequent dispatch and rejects a delayed money receipt as uncertain.
- Bootstrap account denial still permits verified registration eligibility lookup.
- Definitive rejection immediately fences current AuthBloc account and suppresses a previously queued restore; duplicate rejection is coalesced.
- Old-account rejection cannot immediately fence current account.
- A registration submitted against the identity state that is then replaced by restore does not call `registerInvestor`. A later submission against the replacement state does.

Run all applicable CI, preserve exact-revision consolidated browser acceptance, signed-device checks, operator migration history, staging UAT and all financial gates. No live provider configuration changes or deployment authorized. Record final evidence on the PR and do not mark policy-dependent requirements complete.


### Accelerated A01 — authentication intent isolation

B02-12/13/15/17/19, B03-10, DEF-13/GAP-008, AUTH-03/REG-01: bind queued registration to the exact eligible UI state and identity generation observed on submission; reject stale intent after restore or session change before any registration command. Always clear queued intent on handler exit, including logout/revocation early returns. Coalesce concurrent Google sign-in requests and reject interactive dispatch while logout is pending. Two regression cases authored in test/auth_bloc_test.dart. Prior d4505347 Demo run 49177348540 passed; strict analysis failure already corrected; iOS selected compilation ongoing at inspection. Fresh exact-head acceptance required. No new provider, policy, contract, migration or financial behavior; existing findings classifications and staging gates retained.


### A01 exact-head engineering evidence — ac39face

Investor run 49178298481/job 151284907099: strict analysis passed, 282/283 tests passed, all nine new A01 auth/KYC regressions individually passed (two auth, seven KYC). The sole failure is participation_test.dart:201 expecting the obsolete wallet pagination notice 'Unable to load older records'; runtime deliberately uses 'Unable to load more records' because reference ordering is not chronological. Correct assertion and additionally check retained posted row, exact cursor on failure/retry and cleared error. No production behavior or financial safeguards changed. Demo 49178298486/job 151284857864 passed; Deal Broker 49178298517 succeeded with non-applicable app builds; Android/iOS on 49178298530 pending at inspection. Full suite/Web and exact-head native verification remain open. Findings classifications unchanged; no skipped checks treated as passes.

A01 residual classification: B02-05–11 remain policy/provider blocked (POL-01; B02-09 existing same-provider duplicate protection, cross-provider linking blocked). B02-02–04/12–20 retain configured Firebase, browser tabs, device and staging acceptance; no new authentication method authorized. B02-01 and implemented session fences have scoped regression evidence, not full workstream acceptance.
