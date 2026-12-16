import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/activity/domain/account_event.dart';
import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/widgets/investor_dimensions.dart';
import 'package:shehnat_investor/widgets/investor_financial.dart';

/// Typed recorded source only. No inferred financial or notification event.
class RecordedAccountActivityRow extends StatelessWidget {
  const RecordedAccountActivityRow({super.key, required this.event});
  final AccountEvent event;

  InvestorDimension get artwork => switch (event.kind) {
    AccountEventKind.wallet => InvestorDimension.statement,
    AccountEventKind.topUpRequest || AccountEventKind.withdrawalRequest =>
      InvestorDimension.pending,
    AccountEventKind.inbox => InvestorDimension.guide,
  };

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final description = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InvestorDimensionArt(artwork, size: 40),
        const SizedBox(width: 8),
        Expanded(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(copy.activityLabel(event.kind),
              style: Theme.of(context).textTheme.titleSmall),
            Text(formatUtcInstant(context, event.occurredAt)),
          ],
        )),
      ],
    );
    final amount = event.amountCents;
    return Semantics(
      container: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: amount == null || event.kind == AccountEventKind.inbox
            ? description
            : InvestorPairedGroup(
                first: description,
                second: InvestorMoneyText(
                  amount: investorDisplayMoney('USD', amount),
                ),
              ),
      ),
    );
  }
}
