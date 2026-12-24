part of '../investor_companion.dart';

/// Reads only the current authenticated scope. No additional API call, cache,
/// preference or permission is created.
class InvestorCompanionHeader extends StatelessWidget {
  const InvestorCompanionHeader({super.key, this.showAction = true});
  final bool showAction;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthBloc>();
    final session = auth.state;
    final accountId = session is AuthAuthenticated &&
            auth.isCurrentSession(session.account)
        ? session.account.accountId : null;
    final access = context.watch<AccessBloc>().state;
    final presentation = CompanionPresentation.fromAccess(access, accountId);
    return ShehnatPersonalHeader(
      presentation: presentation,
      onViewVerification: () => context.push('/kyc/status'),
      showAction: showAction,
    );
  }
}
