# ADM-010 API contracts — initial engineering slice

Baseline: `d8dca92404f4b758a57ba196c1bcb181652c641c`. This is partial implementation, not acceptance.

- Six existing read routes have concrete success contracts and shared error schemas.
- Offline generation uses the actual Fastify route registry with runtime access disabled.
- Install locked dependencies in both backend and admin, then run `npm run gen:api` in admin. The CI job produces the declaration artifact and checks deterministic regeneration.
- Verified initial PR workflows: contracts 48679586261 (job 149626589666), backend 48679587143, admin 48679586625, adapters 48679586531 and reproducibility 48679586321 all passed at `f2fee652876550b73151c89297a24b88aa0c95ff`.
- Artifact 16471741954 was downloaded and reviewed: 160235 bytes, 5693 lines, 117 API paths, Git blob `3196692b4f0af535095f673b7b298edcb9874fbf`, SHA-256 `8728fbcdd87a61cc5f438fbece7be58b722ed8a4c6167800d018f220854e13b9`. Exact declaration checked in; mandatory drift check replaces optional check. Six read wrappers now consume generated types. New CI pending.
- Remaining staff routes, binary response contracts, financial precision, mutation and remaining wrapper adoption are outstanding. Many operations still have no success content schema; do not treat generated paths as complete contracts.
- Review actual DB command projections before declaring response schemas; do not silently drop fields or change authorization. Verify exact amount representations and receipt replay against real isolated DB tests.
- Coordinate app.ts with PRs #64 and #65, and root tracker updates with #71. Do not overwrite other changes. ADM-011 and ADM-012 remain dependent on stable contracts; #64 already owns browser integration work.
- No live migration, deployment, Firebase configuration or financial gate change. Staging UAT is unchanged.

## Approval and registration receipt slice

All five PR workflows at `157d47ae6db8a150275bd03d5d547f94f15c889a` passed (backend 48681990905 and dependencies 48681990818). Seven additional staff operation contracts are authored from migrations 021, 025, 041, 044 and 049. No handlers, auth, DB commands, or financial gates changed. Serializer tests cover exact payload equality, omitted pending-decision fields, nulls and cents beyond JS safe integer range. Candidate generation artifact is uploaded before the mandatory checked-in drift check, which remains blocking. Generated types for this slice and fresh full cross-client compatibility evidence are pending. Do not merge with stale declarations or unverified consumers.

## Verified declaration and cross-client compatibility gate

At `155aee2ad7ab11b597f02f9704d4f4cc993beff2`, backend integration 48683546919, Admin 48683546990, adapters 48683546985 and dependency reproducibility 48683547076 passed. Contract workflow 48683546942 failed specifically at mandatory checked-in drift; generation and deterministic regeneration passed and artifact 16473692611 was uploaded. Verified declaration: 189154 bytes, Git blob `63fed394df2eb69fd0bfe0a9eb8a47f8f559804f`, SHA-256 `a62ed0ea421e4e0f563477a377d82158e69080f640727160ef8c45e1c58e247a`. Exact artifact content now checked in. Client wrappers adopt generated assignment receipts, reopen, checks, KYC and manager decision responses and exposure update; generated check and decision request types replace manual definitions. No API runtime behavior changed by this declaration-adoption commit.

Backend paths now trigger existing Investor, database, financial calculator and offline staging-security validation workflows on pushes and PRs. No deployment workflow changed. Require fresh green CI plus actual cross-client integration acceptance, including current Deal Broker development branch `feat/deal-broker-app` at `a925bd20eb8a1facbf4803882fff325f503047d1` or later compatible head, and combined Admin browser acceptance (#64). Deal Broker is not yet integrated into main; do not claim full combined acceptance based on standalone checks. Remaining staff success/binary/financial contracts and generated request/response adoption are blockers. No live changes.

## Master data and shareholder administration slice

All nine workflows at `b22d7238f49647ca2067e72b7ff9396e10602c3f` passed (contract 48684221463, backend 48684221488, database 48684221477, Investor 48684221633, dependencies 48684221475, Admin 48684221600, adapters 48684221500, calculator 48684221524, security 48684221508). Deal Broker standalone validation 48682224402 attempt 2 passed; combined acceptance remains open. Eight additional operations on master-data.ts now have concrete response contracts based on effective migrations 001/002/045/053/059. Polymorphic rows preserve fields and nulls; decimal deposit percentage stays text. Candidate regeneration and fresh CI outstanding. PR #79 overlaps generator and ignores declarations; coordination comment 7605809039 requests preserving #78 strict drift policy and reconciling ADM-011/012 separately. No runtime command logic, auth, database migration or gate change.

Six further staff response contracts cover shareholder candidates, PATCH designation, shareholder review/read receipt, KYC detail and manager detail. Effective SQL projections 037/044/059/062/063; historical submitted snapshot objects retain arbitrary existing fields, document bytes and financial cents remain text, nullable review fields preserved. Serializer and OpenAPI tests authored; actual CI and regenerated declarations pending. No authorization or transaction logic changed.

## Master/review declaration adoption

At `c2072a1987f726affa0a7f62251093f0e789eb22`, contract workflow 48685752640 (job 149647930696) successfully generated and uploaded artifact 16474795716 before mandatory drift rejected the prior checked-in file. Retrieved declaration is 251785 bytes, exact Git blob `d01236e34f0cbce391b0b2d296927f8a97b743a0`; checked in unchanged. Nine Admin master/shareholder wrappers consume generated response types; category/goods/country/waiver-review request bodies use generated types. Preserve a common MasterRow return type for heterogeneous mutation consumers; restriction selection is narrowed to backend enum values. KYC and manager historical snapshots still need validated typed field adoption, not unsafe casting. Fresh CI and the remaining contracts are pending. PR #79 at 0802c4b still overlaps generator and request-ID changes; do not merge independently. No live changes.
