# Shehnat Admin

Staff console for owner, reviewer, ops and finance: reviews, listing operations, overdue funding, money, team, audit log, ledger.

Platforms: web and desktop (macOS, Windows). The platform folders are not committed yet. Create them once with Flutter installed:

    cd apps/admin
    flutter create --org com.shehnat --project-name shehnat_admin --platforms=web,macos,windows .

Then `flutter run`. Shared code comes from `packages/` (see the root README).
