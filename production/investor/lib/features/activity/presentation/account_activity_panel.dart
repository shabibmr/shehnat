import 'package:shehnat_investor/widgets/investor_art_panel.dart';
import 'package:shehnat_investor/features/activity/presentation/activity_preview_row.dart';
import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:shehnat_investor/features/activity/domain/account_event.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

final class _ActivitySourceCubit extends Cubit<AccountEventKind?> {
  _ActivitySourceCubit() : super(null);
  void select(AccountEventKind? source) => emit(source);
}

class AccountActivityPanel extends StatelessWidget {
  const AccountActivityPanel({
    super.key,
    this.compact = false,
    this.hideAmounts = false,
  });

  final bool compact;
  final bool hideAmounts;

  /// The page that holds this kind of record. The feed has no status.
  static String _recordPage(AccountEventKind kind) => switch (kind) {
    AccountEventKind.wallet => '/wallet',
    AccountEventKind.topUpRequest => '/wallet/add',
    AccountEventKind.withdrawalRequest => '/wallet/withdraw',
    AccountEventKind.inbox => '/profile/notifications',
  };

  Widget _recent(BuildContext context, List<AccountEvent> events) {
    final copy = InvestorStrings.of(context);
    // The activity reader validates descending timestamp order.
    final ordered = events;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (ordered.isEmpty) ShehnatEmptyState(title: copy.emptyActivity),
        for (final (index, event) in ordered.take(3).indexed) ...[
          if (index > 0) const Divider(height: 1),
          Material(
            type: MaterialType.transparency,
            child: ActivityPreviewRow(
              key: ValueKey('home-activity-${event.kind.name}-${event.id}'),
              title: copy.activityLabel(event.kind),
              time: formatInstant(context, event.occurredAt),
              amount: hideAmounts || event.amountCents == null
                  ? null
                  : usdFromCents(event.amountCents!),
              onTap: () => context.go(_recordPage(event.kind)),
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final scope = context.watch<FinancialScope>();
    if (scope.isClosed) return const SizedBox.shrink();
    final content = BlocProvider(
        key: ObjectKey(scope),
        create: (_) => _ActivitySourceCubit(),
        child: InvestorReadView(
          quietForKyc: true,
          bloc: scope.activity,
          builder: (events) => compact
              ? _recent(context, events)
              : BlocBuilder<_ActivitySourceCubit, AccountEventKind?>(
                builder: (context, source) {
                  final visible = events
                      .where((event) => source == null || event.kind == source)
                      .toList();
                  final labels = <AccountEventKind?, String>{
                    null: copy.infoAllActivity,
                    AccountEventKind.wallet: copy.infoPostedWallet,
                    AccountEventKind.topUpRequest: copy.infoTopUpRequests,
                    AccountEventKind.withdrawalRequest:
                        copy.infoWithdrawalRequests,
                    AccountEventKind.inbox: copy.infoInboxDeliveries,
                  };
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ShehnatSectionHeader(title: copy.infoActivityFilters),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          for (final option in labels.entries)
                            ChoiceChip(
                              key: ValueKey(
                                'activity-source-${option.key?.name ?? 'all'}',
                              ),
                              label: Text(option.value),
                              selected: source == option.key,
                              onSelected: (_) => context
                                  .read<_ActivitySourceCubit>()
                                  .select(option.key),
                            ),
                        ],
                      ),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          copy.infoRecentEventsShown(
                            visible.length,
                            events.length,
                          ),
                        ),
                      ),
                      if (events.isEmpty)
                        ShehnatEmptyState(title: copy.emptyActivity)
                      else if (visible.isEmpty)
                        Text(InvestorStrings().noMatchingEventsInThis),
                      for (final event in visible) ...[
                        const Divider(height: 1),
                        Material(
                          type: MaterialType.transparency,
                          child: InkWell(
                            key: ValueKey(
                              'activity-${event.kind.name}-${event.id}',
                            ),
                            onTap: () => context.go(_recordPage(event.kind)),
                            child: event.amountCents != null
                          ? ShehnatTransactionTile(
                            title: copy.activityLabel(event.kind),
                            amount: copy.usd(
                              usdAmountFromCents(event.amountCents!),
                            ),
                            timestamp: formatInstant(context, event.occurredAt),
                          )
                          : Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: ShehnatSpace.space1,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  copy.activityLabel(event.kind),
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                Text(formatInstant(context, event.occurredAt)),
                              ],
                            ),
                          ),
                          ),
                        ),
                      ],
                      if (source == null ||
                          source == AccountEventKind.wallet ||
                          source == AccountEventKind.topUpRequest ||
                          source == AccountEventKind.withdrawalRequest)
                        TextButton(
                          onPressed: () => context.go('/wallet'),
                          child: Text(InvestorStrings().openWalletHistory),
                        ),
                      if (source == null || source == AccountEventKind.inbox)
                        TextButton(
                          onPressed: () => context.go('/profile/notifications'),
                          child: Text(InvestorStrings().openNotificationInbox),
                        ),
                    ],
                  );
                },
              ),
        ),
    );
    return compact
        ? InvestorCompactPanel(
            title: copy.recentAccountActivity,
            child: content,
          )
        : InvestorArtPanel(
            title: copy.recentAccountActivity,
            illustration: ShehnatArt.documents,
            child: content,
          );
  }
}
