import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// The payout, then the capital and any profit or loss under it. A total has no
/// [date] and is shown large.
class PayoutFigures extends StatelessWidget {
  const PayoutFigures({
    super.key,
    required this.payoutCents,
    required this.capitalCents,
    required this.profitLossCents,
    this.date,
    this.onTap,
  });
  final String payoutCents, capitalCents, profitLossCents;
  final String? date;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final text = Theme.of(context).textTheme;
    final result = BigInt.parse(profitLossCents);
    // No visible label, so the amount is named for a screen reader.
    final payout = Semantics(
      label: '${copy.infoRecordedPayout} ${usdFromCents(payoutCents)}',
      excludeSemantics: true,
      child: ShehnatFitText(
        usdFromCents(payoutCents),
        textDirection: TextDirection.ltr,
        style: (date == null ? text.headlineMedium : text.titleMedium)
            ?.copyWith(
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
      ),
    );
    final figures = Padding(
      padding: const EdgeInsets.symmetric(vertical: ShehnatSpace.space1),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (date case final day?)
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: ShehnatSpace.space2,
              children: [
                Text(day),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(child: payout),
                    if (onTap != null) const Icon(Icons.chevron_right),
                  ],
                ),
              ],
            )
          else
            payout,
          Text(
            [
              '${copy.infoCapital} ${usdFromCents(capitalCents)}',
              if (result != BigInt.zero)
                '${copy.profitOrLossWord(profitLossCents)} '
                    '${usdFromCents(result.abs().toString())}',
            ].join(' · '),
          ),
        ],
      ),
    );
    return onTap == null
        ? figures
        : Material(
            type: MaterialType.transparency,
            child: InkWell(onTap: onTap, child: figures),
          );
  }
}
