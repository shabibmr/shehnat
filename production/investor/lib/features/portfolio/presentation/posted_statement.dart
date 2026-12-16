import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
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
        summary.allocationCount == '0' && returns.items.isEmpty &&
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
          illustration: ShehnatArt.documents,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (empty)
                Text(InvestorStrings.of(context).noPostedSettlements)
              else ...[
                ShehnatMetricGroup(maxColumns: 1, items: [
                  ShehnatDisplayValue(copy.infoRecordedPayout, usdFromCents(summary.payoutCents),
                    numeric: true, total: true),
                ]),
                const Divider(),
                ShehnatMetricGroup(items: [
                  ShehnatDisplayValue(copy.infoPostedCapital, usdFromCents(summary.capitalCents), numeric: true),
                  ShehnatDisplayValue(copy.infoPostedProfitLoss, usdFromCents(summary.profitLossCents), numeric: true),
                  ShehnatDisplayValue(copy.infoPostedAllocations, summary.allocationCount, numeric: true),
                ]),
              ],
              const SizedBox(height: ShehnatSpace.space2),
              ShehnatCallout(
                message: scope,
                tone: agreement == PostedStatementAgreement.conflict
                    ? ShehnatCalloutTone.attention
                    : ShehnatCalloutTone.info,
              ),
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
          ShehnatHeading(InvestorStrings.of(context).postedSettlementReturns),
          const SizedBox(height: 8),
          ShehnatCallout(message: copy.postedHistoryScope),
          if (returns.items.isEmpty)
            ShehnatEmptyState(title: empty ? copy.noPostedSettlements : copy.postedSettlementReturns,
              body: empty ? null : copy.postedStatementPartial,
              illustration: ShehnatArt.portfolio),
          for (final row in returns.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: ShehnatPanel(
                title: InvestorStrings.of(context).postedSettlement,
                illustration: ShehnatArt.documents,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ShehnatMetricGroup(maxColumns: 1, items: [
                      ShehnatDisplayValue(copy.infoRecordedPayout, usdFromCents(row.payoutCents),
                        numeric: true, total: true),
                    ]),
                    const Divider(),
                    ShehnatMetricGroup(maxColumns: 2, items: [
                      ShehnatDisplayValue(copy.infoCapital, usdFromCents(row.capitalCents), numeric: true),
                      ShehnatDisplayValue(copy.infoProfitLoss, usdFromCents(row.profitLossCents), numeric: true),
                    ]),
                    const SizedBox(height: ShehnatSpace.space1),
                    Text(row.postedAt, style: Theme.of(context).textTheme.bodySmall),
                    SelectableText(InvestorStrings.of(context).allocation(row.id)),
                    SelectableText(InvestorStrings.of(context).contribution(row.contributionId)),
                    if (row.versionId != null)
                      SelectableText(InvestorStrings.of(context).holdingRevision('${row.versionId}')),
                    if (onOpenHolding != null)
                      ShehnatButton(
                        label: InvestorStrings.of(context).viewContribution,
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
