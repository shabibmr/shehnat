import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

import 'posted_allocation_figures.dart';

/// Posted settlement records of one exact holding version. Rows are listed one
/// by one and never summed. "Not settled" is stated only when the whole
/// history agrees with the account statement; no pending amount is worked out.
class HoldingSettlement extends StatelessWidget {
  const HoldingSettlement({
    super.key,
    required this.holding,
    required this.summary,
    required this.returns,
  });
  final Holding holding;
  final PostedReturnsSummary summary;
  final PostedReturns returns;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final agreement = postedStatementAgreement(summary, returns);
    if (agreement == PostedStatementAgreement.conflict) {
      return ShehnatCallout(
        message: copy.postedStatementConflict,
        tone: ShehnatCalloutTone.attention,
      );
    }
    final sameListing = returns.items.where(
      (row) => row.listingId == holding.id,
    );
    final rows = sameListing
        .where((row) => row.versionId == holding.versionId)
        .toList();
    if (rows.isNotEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, row) in rows.indexed) ...[
            if (index > 0) const Divider(),
            PostedAllocationFigures(row),
          ],
        ],
      );
    }
    // A record or a holding without a version cannot be matched for certain.
    final unmatched =
        sameListing.isNotEmpty &&
        (holding.versionId == null ||
            sameListing.any((row) => row.versionId == null));
    if (returns.hasMore) return Text(copy.holdingSettlementPartial);
    if (agreement != PostedStatementAgreement.matches || unmatched) {
      return Text(copy.holdingSettlementUnconfirmed);
    }
    return holding.status == 'live'
        ? ShehnatCallout(
            lead: copy.holdingPendingLead,
            message: copy.holdingPending,
          )
        : Text(copy.holdingNoSettlement);
  }
}
