part of '../home_overview.dart';

/// Opens the notification inbox.
class HomeNotificationBell extends StatelessWidget {
  const HomeNotificationBell({super.key});

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    if (context.watch<FinancialScope>().isClosed) return const SizedBox.shrink();
    return IconButton(
      key: const Key('home-notifications'),
      tooltip: copy.notifications,
      iconSize: 28,
      onPressed: () => context.push('/profile/notifications'),
      icon: const Icon(Icons.notifications_outlined),
    );
  }
}
