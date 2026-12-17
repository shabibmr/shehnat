import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:shehnat_investor/widgets/investor_art_panel.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:shehnat_investor/widgets/investor_layout.dart';

import '../data/inbox.dart';

import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart'
    show BlocProvider, BlocBuilder, ReadContext, WatchContext;
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';

import 'inbox_cubit.dart';

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});
  @override
  Widget build(BuildContext context) {
    final api = context.watch<InvestorApi>();
    final auth = context.read<AuthBloc>();
    final session = context.watch<AuthBloc>().state;
    if (session is! AuthAuthenticated ||
        !auth.isCurrentSession(session.account)) {
      return ScaffoldPage(
        illustration: ShehnatArt.notification,
        layout: InvestorPageLayout.detail,
        screenId: 'PROF-NOTIF',
        title: InvestorStrings.of(context).notifications,
        purpose: InvestorStrings.of(context).signInToContinue,
      );
    }
    return BlocProvider<InboxCubit>(
      key: ObjectKey(api),
      create: (_) =>
          InboxCubit(api, current: () => auth.isCurrentSession(session.account))
            ..refresh(),
      child: _InboxView(current: () => auth.isCurrentSession(session.account)),
    );
  }
}

class _InboxView extends StatelessWidget {
  const _InboxView({required this.current});
  final bool Function() current;
  @override
  Widget build(BuildContext context) => BlocBuilder<InboxCubit, InboxState>(
    builder: (context, state) {
      if (!current()) return const SizedBox.shrink();
      final cubit = context.read<InboxCubit>();
      final copy = InvestorStrings.of(context);
      return ScaffoldPage(
        illustration: ShehnatArt.notification,
        layout: InvestorPageLayout.detail,
        screenId: 'PROF-NOTIF',
        title: copy.notifications,
        purpose: InvestorStrings.of(context).yourDeliveredInAppAccount,
        children: [
          InvestorArtPanel(
            title: copy.infoNotificationDelivery,
            illustration: ShehnatArt.notification,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  liveRegion: true,
                  child: Text(
                    state.unreadCount == null
                        ? copy.unreadCountUnavailable
                        : copy.unread(state.unreadCount!),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                Material(
                  type: MaterialType.transparency,
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(copy.unreadOnly),
                    value: state.unreadOnly,
                    onChanged: state.busy
                        ? null
                        : (value) => cubit.refresh(unread: value),
                  ),
                ),
              ],
            ),
          ),
          ScreenButton(
            label: InvestorStrings.of(context).refreshNotifications,
            onPressed: state.busy ? null : () => cubit.refresh(),
          ),
          if (state.loading || state.busy)
            const InvestorLoading(showLabel: false),
          if (state.error != null)
            InvestorNotice(
              message: state.error!,
              tone: ShehnatCalloutTone.error,
            ),
          if (!state.loading && state.error == null && state.items.isEmpty)
            ShehnatEmptyState(
              title: state.unreadOnly
                  ? InvestorStrings.of(context).noUnreadNotifications
                  : InvestorStrings.of(context).noNotifications,
              illustration: ShehnatArt.notification,
            ),
          for (final item in state.items)
            Padding(
              key: ValueKey(item.id),
              padding: const EdgeInsets.only(bottom: 12),
              child: RecordedNoticeCard(
                item: item,
                onMarkRead: state.busy ? null : () => cubit.markRead(item.id),
              ),
            ),
          if (state.cursor != null)
            ScreenButton(
              label: InvestorStrings.of(context).loadOlderNotifications,
              onPressed: state.busy ? null : cubit.more,
            ),
        ],
      );
    },
  );
}

class RecordedNoticeCard extends StatelessWidget {
  const RecordedNoticeCard({super.key, required this.item, this.onMarkRead});
  final InboxItem item;
  final VoidCallback? onMarkRead;
  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    return InvestorCompactPanel(
      title: item.label,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ShehnatMetricGroup(
            minimumCellWidth: 136,
            maxColumns: 2,
            items: [
              ShehnatDisplayValue(
                copy.infoNoticeState,
                item.readAt == null ? copy.unreadLabel : copy.read,
              ),
              ShehnatDisplayValue(
                copy.infoNoticeDeliveredAt,
                formatInstantText(context, item.deliveredAt),
              ),
              if (item.readAt case final readAt?)
                ShehnatDisplayValue(
                  copy.infoNoticeReadAt,
                  formatInstantText(context, readAt),
                ),
            ],
          ),
          if (item.readAt == null)
            TextButton(onPressed: onMarkRead, child: Text(copy.markAsRead)),
        ],
      ),
    );
  }
}
