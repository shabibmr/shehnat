# Iteration 9
Provisional 095 defines a separate NOLOGIN/NOINHERIT report processor capability, granting only the existing atomic job-generation command. Migration preflight and runtime guard reject elevated ownership, raw table/column/sequence access and unrelated security-definer commands. No login, membership, scheduler or deployment. Runtime integration must be validated against actual public security-definer ACLs; any incompatible grants are blockers, not grounds to weaken the checks. Existing requester-scoped job workflow and bounded exports remain unchanged. Further report types should follow approved requirements, not speculative scope growth. Retention, production scheduling, canonical API declarations and integration/acceptance remain outstanding.

## Iteration 10
Lease one pool client across capability verification and job processing to eliminate cross-connection privilege-check/claim drift. Validate job budget before checkout; release on abort and discard on failure. No new grants, scheduler or production runtime. Regression coverage authored; fresh acceptance pending.

## Iteration 11
Existing CI at d7bd0596: backend job 150506446960 and API generation job 150506446856 failed during TypeScript parsing of treasury-export-jobs.ts:20. Remove accidentally duplicated route block embedded in the list limit regex and restore anchored 1–50 query validation. Preserve all five intended routes, authorization and no-store headers. Fresh backend and exact API generation required; no financial or runtime activation.
