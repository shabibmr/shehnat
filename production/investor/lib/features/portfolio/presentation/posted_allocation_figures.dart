import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:shehnat_investor/participation/data.dart';

import 'payout_figures.dart';

/// One posted allocation, each figure exactly as the server recorded it.
class PostedAllocationFigures extends StatelessWidget {
  const PostedAllocationFigures(this.row, {super.key, this.onTap});
  final PostedReturn row;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => PayoutFigures(
    date: formatDateText(row.postedAt),
    payoutCents: row.payoutCents,
    capitalCents: row.capitalCents,
    profitLossCents: row.profitLossCents,
    onTap: onTap,
  );
}
