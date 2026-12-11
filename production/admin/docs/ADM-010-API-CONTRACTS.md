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
