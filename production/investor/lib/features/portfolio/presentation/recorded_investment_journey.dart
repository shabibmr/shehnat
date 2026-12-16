import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/widgets/investor_dimensions.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// Only actual milestone records are illustrated. A stage number must never
/// imply that missing earlier steps occurred, or that a payout was posted.
class RecordedInvestmentJourney extends StatelessWidget {
  const RecordedInvestmentJourney({super.key, required this.milestones});
  final List<ShipmentMilestone> milestones;

  static InvestorDimension illustrationFor(int stage) => switch (stage) {
    1 => InvestorDimension.warehouse,
    2 => InvestorDimension.truck,
    3 => InvestorDimension.port,
    4 => InvestorDimension.destination,
    5 => InvestorDimension.contribution,
    _ => InvestorDimension.pending,
  };

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(header: true, child: Text(copy.recordedMilestones,
          style: Theme.of(context).textTheme.titleMedium)),
        if (milestones.isEmpty) Text(copy.noMilestones),
        for (final milestone in milestones)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: ShehnatSpace.space1),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InvestorDimensionArt(illustrationFor(milestone.stage), size: 48),
                const SizedBox(width: ShehnatSpace.space2),
                Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Stage 6 is not independent evidence of a personal
                    // settlement. Keep its raw recorded stage description.
                    if (milestone.stage >= 1 && milestone.stage <= 5)
                      Text(copy.homeStage(milestone.stage)),
                    SelectableText(copy.milestone(milestone.stage, milestone.recordedAt)),
                  ],
                )),
              ],
            ),
          ),
      ],
    );
  }
}

/// Keep the exact existing localized monetary statement intact for assistive
/// technology and regressions, with consistent tabular, trailing alignment.
class PortfolioRecordedFact extends StatelessWidget {
  const PortfolioRecordedFact(this.value, {super.key, this.emphasis = false});
  final String value;
  final bool emphasis;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: Text(value, textAlign: TextAlign.right, softWrap: true,
      style: (emphasis ? Theme.of(context).textTheme.titleLarge
          : Theme.of(context).textTheme.bodyLarge)?.copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
        fontWeight: emphasis ? FontWeight.w600 : null,
      )),
  );
}
