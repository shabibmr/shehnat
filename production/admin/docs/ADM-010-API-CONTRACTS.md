# ADM-010 API contracts — initial engineering slice

Baseline: `d8dca92404f4b758a57ba196c1bcb181652c641c`. This is partial implementation, not acceptance.

- Six existing read routes have concrete success contracts and shared error schemas.
- Offline generation uses the actual Fastify route registry with runtime access disabled.
- Install locked dependencies in both backend and admin, then run `npm run gen:api` in admin. The CI job produces the declaration artifact and checks deterministic regeneration.
- The generated declaration must be reviewed and checked in; remaining staff routes, binary response contracts, financial precision and generated client wrapper adoption are outstanding.
- Review actual DB command projections before declaring response schemas; do not silently drop fields or change authorization. Verify exact amount representations and receipt replay against real isolated DB tests.
- Coordinate app.ts with PRs #64 and #65, and root tracker updates with #71. Do not overwrite other changes. ADM-011 and ADM-012 remain dependent on stable contracts; #64 already owns browser integration work.
- No live migration, deployment, Firebase configuration or financial gate change. Staging UAT is unchanged.
