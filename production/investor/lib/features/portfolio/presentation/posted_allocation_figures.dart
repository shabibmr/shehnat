import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// One posted allocation, each figure exactly as the server recorded it.
class PostedAllocationFigures extends StatelessWidget {
  const PostedAllocationFigures(this.row, {super.key});
  final PostedReturn row;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ShehnatMetricGroup(
          minimumCellWidth: 136,
          maxColumns: 1,
          items: [
            ShehnatDisplayValue(
              copy.infoRecordedPayout,
              usdFromCents(row.payoutCents),
              numeric: true,
              total: true,
              metadata: copy.payoutMakeup,
            ),
          ],
        ),
        const Divider(),
        ShehnatMetricGroup(
          minimumCellWidth: 136,
          maxColumns: 2,
          items: [
            ShehnatDisplayValue(
              copy.infoCapital,
              usdFromCents(row.capitalCents),
              numeric: true,
            ),
            ShehnatDisplayValue(
              copy.infoProfitLoss,
              usdFromCents(row.profitLossCents),
              numeric: true,
              metadata: copy.profitOrLossWord(row.profitLossCents),
            ),
          ],
        ),
        const SizedBox(height: ShehnatSpace.space1),
        Text(
          formatInstantText(context, row.postedAt),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}
