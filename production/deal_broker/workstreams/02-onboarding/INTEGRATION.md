# Integration contract

On the integration branch, construct OnboardingRepository from the current BrokerIdentity.api and its post method. Mount BrokerOnboardingPage only while BrokerIdentity.state is onboarding and the API exists. Use ValueKey(identity.generation), capture the exact API and generation in isCurrent, and verify both plus the onboarding state on every callback. onRefreshAccess invokes identity.refresh. Preserve the auth shell logout controls and locale. Never retain an old API or form across account changes.

Do not enable manager submission before the approved versioned deed and company contracts are implemented. No synthetic acceptance. KYC renewal, trading evidence recovery, full decision history, exposure and amendment APIs remain separate blockers. Merge dependency additions and regenerate the lockfile using the pinned Flutter SDK before verification.
