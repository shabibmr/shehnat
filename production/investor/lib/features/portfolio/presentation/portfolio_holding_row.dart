import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/participation/journey_page.dart';
import 'package:shehnat_investor/widgets/opportunity_card.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// One shipment holding: the investor's money and progress along its stages.
class PortfolioHoldingRow extends StatelessWidget {
  const PortfolioHoldingRow(this.holding, {super.key, required this.quantities});

  final Holding holding;
  final Widget quantities;

  @override
  Widget build(BuildContext context) {
    final h = holding;
    final copy = InvestorStrings.of(context);
    final text = Theme.of(context).textTheme;
    final amount = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Semantics(
            label:
                '${copy.infoContributed} ${usdFromCents(h.contributedCents)}',
            excludeSemantics: true,
            child: ShehnatFitText(
              usdFromCents(h.contributedCents),
              textDirection: TextDirection.ltr,
              style: text.titleMedium?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
        const Icon(Icons.chevron_right),
      ],
    );
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: ValueKey('holding-${h.id}-${h.versionId}'),
        onTap: () =>
            context.push(holdingLocation(h.id, versionId: h.versionId)),
        child: Padding(
          padding: const EdgeInsets.only(top: ShehnatSpace.space2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: ShehnatSpace.space2,
                children: [
                  Text(h.name, style: text.titleMedium),
                  amount,
                ],
              ),
              // The words below say the stage; the bar only pictures it.
              if (h.stage >= 0 && h.stage <= 6)
                ExcludeSemantics(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: ShehnatSpace.space1,
                    ),
                    child: ShehnatFundingProgress(
                      basisPoints: h.stage * 10000 ~/ 6,
                      label: '',
                      unavailableLabel: '',
                      marker: const SailingShip(),
                    ),
                  ),
                ),
              // Stage 5 is a sale or a write-off. The list cannot tell which;
              // the holding page can.
              Wrap(
                spacing: ShehnatSpace.space2,
                children: [
                  Text(
                    h.stage == 5
                        ? copy.soldOrWrittenOff
                        : copy.homeStage(h.stage),
                  ),
                  if (h.status != 'live') Text(copy.listingStatus(h.status)),
                  quantities,
                ],
              ),
              if (h.refundedCents != '0')
                Text('${copy.refundedLabel} ${usdFromCents(h.refundedCents)}'),
              if (h.dealAmountCents case final deal?)
                Text(
                  '${copy.dealAmount} ${usdFromCents(deal)}',
                  style: text.bodySmall,
                ),
              const SizedBox(height: ShehnatSpace.space2),
              const Divider(height: 1),
            ],
          ),
        ),
      ),
    );
  }
}
