part of '../home_overview.dart';

/// Welcomes the current session's investor by their verified name.
class HomeGreeting extends StatelessWidget {
  const HomeGreeting({super.key});

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final theme = Theme.of(context).textTheme;
    final access = context.watch<AccessBloc>().state;
    final auth = context.watch<AuthBloc>();
    final session = auth.state;
    final accountId =
        session is AuthAuthenticated && auth.isCurrentSession(session.account)
        ? session.account.accountId
        : null;
    final name = CompanionPresentation.fromAccess(access, accountId).name;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          copy.homeBrand,
          style: theme.labelLarge?.copyWith(
            color: ShehnatTokens.of(context).primary,
            fontWeight: FontWeight.w700,
          ),
        ),
        Semantics(
          header: true,
          child: ShehnatFitText(
            name == null ? copy.homeHi : copy.homeHiName(name),
            style: theme.headlineSmall,
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
  }
}
