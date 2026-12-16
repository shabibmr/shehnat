import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// Posted capital, profit or loss, and payout. History rows stay hidden when
/// they do not match the account statement.
class PostedSettlementView extends StatelessWidget {
  const PostedSettlementView({
    super.key,
    required this.summary,
    required this.returns,
    this.showHistory = false,
    this.onOpen,
    this.onOpenHolding,
  });

  final PostedReturnsSummary summary;
  final PostedReturns returns;
  final bool showHistory;
  final VoidCallback? onOpen;
  final void Function(String listingId, String? versionId)? onOpenHolding;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final agreement = postedStatementAgreement(summary, returns);
    final empty =
        summary.allocationCount == '0' &&
        agreement != PostedStatementAgreement.conflict;
    final scope = switch (agreement) {
      PostedStatementAgreement.matches => copy.postedStatementMatched,
      PostedStatementAgreement.partial => copy.postedStatementPartial,
      PostedStatementAgreement.conflict => copy.postedStatementConflict,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ShehnatPanel(
          title: copy.postedStatementTitle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (empty)
                Text(InvestorStrings.of(context).noPostedSettlements)
              else ...[
                Text(
                  'Posted capital · USD ${usdAmountFromCents(summary.capitalCents)}',
                ),
                Text(
                  'Posted profit / loss · USD ${usdAmountFromCents(summary.profitLossCents)}',
                ),
                Text(
                  'Recorded payout · USD ${usdAmountFromCents(summary.payoutCents)}',
                ),
                Text(copy.postedAllocationCount(summary.allocationCount)),
              ],
              Text(scope),
              if (onOpen != null)
                ShehnatButton(
                  label: copy.viewPostedSettlements,
                  onPressed: onOpen,
                  variant: ShehnatButtonVariant.secondary,
                ),
            ],
          ),
        ),
        if (showHistory && agreement != PostedStatementAgreement.conflict) ...[
          const SizedBox(height: 16),
          Text(
            'Posted settlement returns',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          ShehnatCallout(message: copy.postedHistoryScope),
          if (returns.items.isEmpty)
            const ShehnatEmptyState(title: 'No posted settlements'),
          for (final row in returns.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: ShehnatPanel(
                title: 'Posted settlement',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Capital · USD ${usdAmountFromCents(row.capitalCents)}',
                    ),
                    Text(
                      'Profit / loss · USD ${usdAmountFromCents(row.profitLossCents)}',
                    ),
                    Text(
                      'Recorded payout · USD ${usdAmountFromCents(row.payoutCents)}',
                    ),
                    Text(row.postedAt),
                    SelectableText(InvestorStrings.of(context).allocation(row.id)),
                    SelectableText(InvestorStrings.of(context).contribution(row.contributionId)),
                    if (row.versionId != null)
                      SelectableText(InvestorStrings.of(context).holdingRevision('${row.versionId}')),
                    if (onOpenHolding != null)
                      ShehnatButton(
                        label: 'View contribution',
                        onPressed: () =>
                            onOpenHolding!(row.listingId, row.versionId),
                        variant: ShehnatButtonVariant.secondary,
                      ),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }
}
