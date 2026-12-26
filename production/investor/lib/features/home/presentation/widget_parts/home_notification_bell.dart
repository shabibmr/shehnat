part of '../home_overview.dart';

/// Unread count comes from the server; the badge is omitted if it cannot be read.
class HomeNotificationBell extends StatelessWidget {
  const HomeNotificationBell({super.key});

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final scope = context.watch<FinancialScope>();
    if (scope.isClosed) return const SizedBox.shrink();
    return BlocBuilder<ReadBloc<String>, ReadState<String>>(
      bloc: scope.unreadNotifications,
      builder: (context, state) {
        final count = state is ReadReady<String>
            ? BigInt.parse(state.value)
            : BigInt.zero;
        final endPad = MediaQuery.textScalerOf(context).scale(22);
        const bellIcon = Icon(Icons.notifications_outlined, size: 28);
        return IconButton(
          key: const Key('home-notifications'),
          tooltip: copy.notifications,
          iconSize: 28,
          onPressed: () async {
            await context.push('/profile/notifications');
            if (!scope.isClosed) {
              scope.unreadNotifications.add(const ReadRequested(silent: true));
            }
          },
          icon: count <= BigInt.zero
              ? bellIcon
              : Stack(
                  alignment: AlignmentDirectional.bottomStart,
                  children: [
                    Padding(
                      padding: EdgeInsetsDirectional.fromSTEB(2, 10, endPad, 2),
                      child: bellIcon,
                    ),
                    PositionedDirectional(
                      top: 2,
                      end: 0,
                      child: Badge(
                        label: Text(
                          count > BigInt.from(99) ? '99+' : '$count',
                        ),
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }
}
