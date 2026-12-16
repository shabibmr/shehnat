import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:shehnat_investor/features/activity/domain/account_event.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/widgets/investor_financial.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

final class _ActivitySourceCubit extends Cubit<AccountEventKind?> {
  _ActivitySourceCubit() : super(null);
  void select(AccountEventKind? source) => emit(source);
}

class AccountActivityPanel extends StatelessWidget {
  const AccountActivityPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final scope = context.watch<FinancialScope>();
    return ShehnatPanel(
      title: copy.recentAccountActivity,
      illustration: ShehnatArt.documents,
      child: BlocProvider(
        key: ObjectKey(scope),
        create: (_) => _ActivitySourceCubit(),
        child: InvestorReadView(
          bloc: scope.activity,
          builder: (events) => BlocBuilder<_ActivitySourceCubit, AccountEventKind?>(
            builder: (context, source) {
              final visible = events.where((event) =>
                  source == null || event.kind == source).toList();
              const labels = <AccountEventKind?, String>{
                null: 'All activity',
                AccountEventKind.wallet: 'Posted wallet',
                AccountEventKind.topUpRequest: 'Top-up requests',
                AccountEventKind.withdrawalRequest: 'Withdrawal requests',
                AccountEventKind.inbox: 'Inbox deliveries',
              };
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(copy.activityScope),
                  Text(copy.requestStatusIsNotProof),
                  Text(InvestorStrings().sourceFiltersApplyOnlyTo),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final option in labels.entries)
                        ChoiceChip(
                          key: ValueKey('activity-source-${option.key?.name ?? 'all'}'),
                          label: Text(option.value),
                          selected: source == option.key,
                          onSelected: (_) => context.read<_ActivitySourceCubit>()
                              .select(option.key),
                        ),
                    ],
                  ),
                  Semantics(
                    liveRegion: true,
                    child: Text('${visible.length} of ${events.length} recent events shown'),
                  ),
                  if (events.isEmpty)
                    ShehnatEmptyState(title: copy.emptyActivity)
                  else if (visible.isEmpty)
                    Text(InvestorStrings().noMatchingEventsInThis),
                  for (final event in visible)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Semantics(
                        container: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(copy.activityLabel(event.kind),
                              style: Theme.of(context).textTheme.titleSmall),
                            if (event.amountCents case final amount?)
                              InvestorMoneyText(amount:investorDisplayMoney('USD',amount)),
                            ShehnatFact(formatUtcInstant(context, event.occurredAt)),
                          ],
                        ),
                      ),
                    ),
                  if (source == null || source == AccountEventKind.wallet ||
                      source == AccountEventKind.topUpRequest || source == AccountEventKind.withdrawalRequest)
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
      ),
    );
  }
}
