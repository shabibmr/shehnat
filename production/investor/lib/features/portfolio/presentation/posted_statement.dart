import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

import 'payout_figures.dart';
import 'posted_allocation_figures.dart';

/// Posted capital, profit or loss, and payout. History rows stay hidden when
/// they do not match the account statement.
class PostedSettlementView extends StatelessWidget {
  const PostedSettlementView({
    super.key,
    required this.summary,
    required this.returns,
    this.showHistory = false,
    this.showEmpty = false,
    this.showTotals = true,
    this.onOpen,
    this.onOpenHolding,
  });

  final PostedReturnsSummary summary;
  final PostedReturns returns;
  final bool showHistory;

  /// False where the screen already shows the result.
  final bool showTotals;

  /// Says there is nothing, for a screen the investor opened to see results.
  /// Elsewhere an empty statement takes no space.
  final bool showEmpty;
  final VoidCallback? onOpen;
  final void Function(String listingId, String? versionId)? onOpenHolding;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final agreement = postedStatementAgreement(summary, returns);
    if (summary.allocationCount == '0' &&
        returns.items.isEmpty &&
        agreement != PostedStatementAgreement.conflict) {
      return showEmpty
          ? Text(copy.noPostedSettlements)
          : const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showTotals) ...[
          ShehnatHeading(copy.resultsTitle),
          PayoutFigures(
            payoutCents: summary.payoutCents,
            capitalCents: summary.capitalCents,
            profitLossCents: summary.profitLossCents,
          ),
        ],
        if (agreement == PostedStatementAgreement.conflict)
          ShehnatCallout(
            message: copy.postedStatementConflict,
            tone: ShehnatCalloutTone.attention,
          ),
        if (onOpen != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: onOpen,
              child: Text(copy.viewPostedSettlements),
            ),
          ),
        if (showHistory && agreement != PostedStatementAgreement.conflict)
          for (final row in returns.items) ...[
            const Divider(),
            PostedAllocationFigures(
              row,
              onTap: onOpenHolding == null
                  ? null
                  : () => onOpenHolding!(row.listingId, row.versionId),
            ),
          ],
      ],
    );
  }
}
