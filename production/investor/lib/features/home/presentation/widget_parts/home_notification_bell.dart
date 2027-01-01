part of '../home_overview.dart';

/// Opens the notification inbox.
class HomeNotificationBell extends StatelessWidget {
  const HomeNotificationBell({super.key});

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    if (context.watch<FinancialScope>().isClosed) return const SizedBox.shrink();
    final notifications = context.read<NotificationCoordinator?>();
    final button = IconButton(
      key: const Key('home-notifications'),
      tooltip: copy.notifications,
      iconSize: 28,
      onPressed: () => context.push('/profile/notifications'),
      icon: const Icon(Icons.notifications_outlined),
    );
    if (notifications == null) return button;
    return ListenableBuilder(
      listenable: notifications,
      builder: (context, _) => Badge(
        isLabelVisible: (notifications.unreadCount ?? '0') != '0',
        label: Text(notifications.unreadCount ?? ''),
        offset: const Offset(-6, 6),
        child: button,
      ),
    );
  }
}
