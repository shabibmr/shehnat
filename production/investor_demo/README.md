# SHEHNAT isolated Investor Demo (INV-16)

Standalone **web-only engineering candidate**. This is not the production Investor App, a production account, or the old Demo/backend. It has its own Flutter package, no API client, no Firebase, no authentication, no HTTP client dependency (only Flutter, material_ui and audited shared UI), no persistent account data, no document picker, no money commands. All practice balances are fictional integer cents; a simulated contribution changes only local in-memory state. Every screen is labeled Demo. No real personal or financial information should be entered.

A new synthetic session starts from fixed fixtures; its 30-minute absolute expiry, reset and end all discard prior state. Browser refresh also discards state. The 30-minute duration is a proposed engineering default, not an approved business retention policy.

## Validation and build
```sh
python3 scripts/check_isolation.py
flutter pub get
flutter analyze
flutter test
flutter build web --release --base-href /investor-demo/ --no-web-resources-cdn
```

CI builds this package independently and does not publish it. For future hosting use a separate origin with no production session cookies, no production API proxy, no production credentials, and no public deployment until acceptance. Local fictional journeys cover registration, funding, shipment progress, settlement, withdrawal, equity and a session statement. Native distribution, an approved production entry, hosted-origin acceptance and product approval remain pending. Production Investor configuration and backend are unchanged. Do not copy this build over the production Investor artifact.

## Candidate isolation and scope
The local web document has a restrictive CSP limiting network connections to the demo origin. The eventual dedicated origin must serve static demo assets only (no API proxy, cookies or credentials), with a server-side CSP including frame-ancestors 'none'. Sample screens now include local consent/checklist review, notice read markers, exact-cent entry history, review-only funding and treasury examples, a sample payout account, fictional deposits and withdrawals, a zero-profit settlement, a fixed distribution and a session statement. They are not equivalent production workflows. The shared theme is sourced from shehnat_ui; static isolation checks also cover that package's runtime manifest and Dart imports. Browser runtime/CSP compatibility, request capture, storage checks, full interaction parity, expiry policy and native distribution remain unverified. Do not publish this candidate.

The CI browser acceptance script serves the built artifact on an ephemeral static-only localhost origin, exercises start/reset/end/reload, records requests, checks policy violations and account storage. This test is not an actual hosting or deployment acceptance; the separate real origin remains a release requirement.

### Additional local walkthrough candidate

Fixed fictional bank review, illustrative shipment milestones and an exact practice-wallet statement derived solely from local contribution debits. These reviews do not change the balance, create a real bank account or simulate settlement entitlement. No new dependency, credential, persistence or network capability. Two regression cases authored; fresh demo CI and authorized-origin acceptance remain outstanding. POL-16 and complete production parity remain open.
