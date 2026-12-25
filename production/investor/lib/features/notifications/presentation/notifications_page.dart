import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:shehnat_investor/widgets/investor_art_panel.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';

import '../data/inbox.dart';

import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart'
    show BlocProvider, BlocBuilder, BlocListener, ReadContext, WatchContext;
import 'package:go_router/go_router.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/participation/journey_page.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';

import 'inbox_cubit.dart';

// Shareable widgets each live in a separately named part file.
part 'widget_parts/recorded_notice_card.dart';

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});
  @override
  Widget build(BuildContext context) {
    final api = context.watch<InvestorApi>();
    final auth = context.read<AuthBloc>();
    final session = context.watch<AuthBloc>().state;
    if (session is! AuthAuthenticated ||
        !auth.isCurrentSession(session.account)) {
      return JourneyPage(
        id: 'PROF-NOTIF',
        title: InvestorStrings.of(context).notifications,
        child: Text(InvestorStrings.of(context).signInToContinue),
      );
    }
    return BlocProvider<InboxCubit>(
      key: ObjectKey(api),
      create: (_) =>
          InboxCubit(api, current: () => auth.isCurrentSession(session.account))
            ..refresh(),
      // Keeps the Home badge in step with what the inbox has just read.
      child: BlocListener<InboxCubit, InboxState>(
        listenWhen: (previous, next) =>
            next.unreadCount != null &&
            next.unreadCount != previous.unreadCount,
        listener: (context, state) {
          final scope = context.read<FinancialScope?>();
          if (scope != null && !scope.isClosed) {
            scope.unreadNotifications.add(const ReadRequested(silent: true));
          }
        },
        child: _InboxView(
          current: () => auth.isCurrentSession(session.account),
        ),
      ),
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
      final verified =
          context.watch<AccessBloc?>()?.state.canOpenWalletCommands ?? false;
      VoidCallback? open(InboxItem item) {
        final target = item.target;
        if (target == null || (!verified && !target.startsWith('/kyc'))) {
          return null;
        }
        return () {
          if (current()) context.go(target);
        };
      }

      String day(InboxItem item) => formatDateText(item.deliveredAt);
      return JourneyPage(
        id: 'PROF-NOTIF',
        title: copy.notifications,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              InvestorStrings.of(context).yourDeliveredInAppAccount,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: ShehnatTokens.of(context).inkMuted,
              ),
            ),
            const SizedBox(height: ShehnatSpace.space2),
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
            variant: ShehnatButtonVariant.secondary,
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
          // Day headings only; the server's order is kept.
          for (final (i, item) in state.items.indexed) ...[
            if (i == 0 || day(state.items[i - 1]) != day(item))
              ShehnatSectionHeader(title: day(item)),
            Padding(
              key: ValueKey(item.id),
              padding: const EdgeInsets.only(bottom: 12),
              child: RecordedNoticeCard(
                item: item,
                onMarkRead: state.busy ? null : () => cubit.markRead(item.id),
                onOpen: open(item),
              ),
            ),
          ],
          if (state.cursor != null)
            ScreenButton(
              label: InvestorStrings.of(context).loadOlderNotifications,
              variant: ShehnatButtonVariant.secondary,
              onPressed: state.busy ? null : cubit.more,
            ),
        ],
        ),
      );
    },
  );
}


