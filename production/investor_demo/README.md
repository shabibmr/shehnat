# SHEHNAT isolated Investor Demo (INV-16)

Standalone **web-only engineering candidate**. This is not the production Investor App, a production account, or the old Demo/backend. It has its own Flutter package, no API client, no Firebase, no authentication, no HTTP client dependency (only Flutter and material_ui), no persistent account data, no document picker, no money commands. All practice balances are fictional integer cents; a simulated contribution changes only local in-memory state. Every screen is labeled Demo. No real personal or financial information should be entered.

A new synthetic session starts from fixed fixtures; its 30-minute absolute expiry, reset and end all discard prior state. Browser refresh also discards state. The 30-minute duration is a proposed engineering default, not an approved business retention policy.

## Validation and build
```sh
python3 scripts/check_isolation.py
flutter pub get
flutter analyze
flutter test
flutter build web --release --base-href /investor-demo/ --no-web-resources-cdn
```

CI builds this package independently and does not publish it. For future hosting use a separate origin with no production session cookies, no production API proxy, no production credentials, and no public deployment until acceptance. Native distribution, a full production-screen walkthrough, browser network-isolation acceptance and product approval remain pending. Production Investor configuration and backend are unchanged. Do not copy this build over the production Investor artifact.
