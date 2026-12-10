# Investor architecture decisions

- Flutter with feature-first Clean Architecture for new modules. Keep each feature's data, domain and presentation boundaries explicit.
- flutter_bloc; each BLoC has its own folder with separate bloc, event and sealed immutable state files. Simple local state may use a Cubit and separate state file. No direct API calls from widgets.
- RepositoryProvider and BlocProvider for dependency injection; GoRouter for navigation.
- Preserve existing typed records, shared widgets and theme. The supplied SHEHNAT design-system PDF is the visual authority; reconcile exact tokens against the original repository design assets before changing appearance.
- Adopt Very Good lint/test conventions incrementally; do not regenerate the project. bloc_test is included; strict lint migration and Dio migration remain follow-up tasks.
- Firebase Google sign-in, verified backend identity, registration, refresh before the 15-minute token-age limit, sign-out and session restoration are required; debug token support is not a production login.
- Staging web: https://staging.algoray.tech/investor/; build with base href /investor/. API origin https://staging.algoray.tech (client appends /api/v1). Preserve Admin at / and proxy /api/ and /health/. Financial execution stays disabled.
- This foundation does not implement Firebase, live feature screens, web deployment or acceptance. Verify Flutter analyze/test and all target builds before merge.
