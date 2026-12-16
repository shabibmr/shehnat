# SHEHNAT repository instructions

The target is the full Shehnat platform. Every item in the trackers is required; priorities set the order of work only. Do not propose reduced scope or date-based phases. Financial safeguards and approval gates still apply.

A **Demo account** is a type of login: the person uses the app, but no real money is involved.

The platform is built in `production/` and `database/`; `Demo/` is the old prototype.

For every Investor and Deal Broker task, read [the CI policy](docs/development/CI_POLICY_V2.md) before editing. Keep development batch PRs draft; one rotating platform build per ordinary iteration, prioritize the affected platform, and run full exact-HEAD Web, Android and iOS acceptance at batch completion on synchronized main. Preserve applicable strict analysis, exact lockfiles, unit/widget, backend, security, database, API drift and financial checks. Never count deferred or skipped builds as passes. Verify required branch protection before relying on automatic enforcement. Preserve all residual tasks, original branches, migration identities, mandatory consolidated browser acceptance and staging UAT. No skip CI, fabricated evidence, unnecessary reruns, unauthorized deployment, live migrations or financial activation. Record exact SHA and workflow/job evidence before merge. Do not assume conversation history authorizes policy changes.

For PR #139 only, apply the owner-authorized temporary draft-only Web exception in CI Policy V2. Do not treat native deferral as acceptance or extend this exception to other PRs or final acceptance.
