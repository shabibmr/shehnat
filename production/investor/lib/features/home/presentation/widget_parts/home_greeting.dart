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
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child: ShehnatFitText(
            name == null ? copy.homeHi : copy.homeHiName(name),
            style: theme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        Text(copy.homeJourneySubtitle, style: theme.bodyLarge),
      ],
    );
  }
}
