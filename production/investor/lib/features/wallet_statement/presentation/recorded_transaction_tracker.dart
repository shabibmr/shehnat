import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/top_up/data/top_up_history.dart';
import 'package:shehnat_investor/features/withdrawal/data/withdrawal_data.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/widgets/investor_dimensions.dart';
import 'package:shehnat_investor/widgets/investor_financial.dart';

/// A single recorded state, not a fabricated sequence of completed steps.
/// Positive ledger evidence is distinct from external payment finality.
class RecordedTransactionTracker extends StatelessWidget {
  const RecordedTransactionTracker.deposit({super.key, required TopUpRequest item})
      : depositRecord = item, withdrawalRecord = null;
  const RecordedTransactionTracker.withdrawal({super.key, required WithdrawalRecord item})
      : withdrawalRecord = item, depositRecord = null;

  final TopUpRequest? depositRecord;
  final WithdrawalRecord? withdrawalRecord;

  InvestorDimension get artwork {
    final deposit = depositRecord;
    if (deposit != null) {
      if (deposit.reversalJournalId != null) return InvestorDimension.recovery;
      if (deposit.status == 'credited' && deposit.creditJournalId != null) {
        return InvestorDimension.statement;
      }
      return switch (deposit.status) {
        'failed' || 'expired' || 'reversed' => InvestorDimension.recovery,
        'pending' || 'review' || 'processing' => InvestorDimension.pending,
        _ => InvestorDimension.statement,
      };
    }
    final withdrawal = withdrawalRecord!;
    if (withdrawal.payoutJournalId != null) return InvestorDimension.statement;
    return switch ((withdrawal.status, withdrawal.holdStatus)) {
      ('failed', 'released') || ('rejected', 'released') ||
      ('cancelled', 'released') => InvestorDimension.recovery,
      ('pending', 'held') || ('review', 'held') ||
      ('approved', 'held') || ('processing', 'held') => InvestorDimension.pending,
      _ => InvestorDimension.statement,
    };
  }

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final deposit = depositRecord;
    final withdrawal = withdrawalRecord;
    final status = deposit != null
        ? copy.recordedRequestStatus(deposit.status)
        : copy.statusHold(withdrawal!.status, withdrawal!.holdStatus);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InvestorPairedGroup(
          first: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InvestorDimensionArt(artwork, size: 40),
              const SizedBox(width: 8),
              Expanded(child: Semantics(header: true, child: Text(status))),
            ],
          ),
          second: InvestorMoneyText(amount: investorDisplayMoney(
            deposit?.currency ?? 'USD',
            deposit?.amountCents ?? withdrawal!.amountCents,
          )),
        ),
        Text(deposit?.statusExplanation ?? withdrawal!.statusExplanation),
      ],
    );
  }
}
