/// Use-case boundary for account entry (DBR-009/010). Implemented by the
/// generation-scoped identity in the data layer; BLoCs depend only on this.
enum SignInOutcome { signedIn, cancelled }

abstract interface class AccountSessionActions {
  /// Google sign-in through the configured provider.
  Future<SignInOutcome> signInWithGoogle();

  /// Creates the shared SHEHNAT customer account (one party per identity).
  /// Duplicate-safe: a lost response is recovered by re-reading the account.
  Future<void> createAccount(String firstName, String displayName);

  /// Records the Deal Broker role choice for the current identity generation.
  /// No role is granted client-side; onboarding then requests it from the
  /// backend through KYC and manager_registration.
  Future<void> selectDealBrokerRole();
}

final class SignInWithGoogle {
  const SignInWithGoogle(this.actions);
  final AccountSessionActions actions;
  Future<SignInOutcome> call() => actions.signInWithGoogle();
}

final class CreateBrokerAccount {
  const CreateBrokerAccount(this.actions);
  final AccountSessionActions actions;
  Future<void> call(String firstName, String displayName) =>
      actions.createAccount(firstName, displayName);
}

final class SelectDealBrokerRole {
  const SelectDealBrokerRole(this.actions);
  final AccountSessionActions actions;
  Future<void> call() => actions.selectDealBrokerRole();
}
