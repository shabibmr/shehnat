part of '../journey_page.dart';

class ShareholderTerms extends StatelessWidget {
  const ShareholderTerms(this.terms, {super.key});
  final ShareholderDisclosure terms;

  @override
  Widget build(BuildContext context) {
    final t = ShehnatTokens.of(context);
    final text = Theme.of(context).textTheme;
    final copy = InvestorStrings.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.surfaceSubtle,
        borderRadius: BorderRadius.circular(ShehnatRadius.card),
        border: Border.fromBorderSide(
          context.dependOnInheritedWidgetOfExactType<GoldBorders>() != null
              ? GoldBorders.side
              : BorderSide(color: t.lineStrong),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Row(
              spacing: 8,
              children: [
                Icon(Icons.verified_outlined, size: 18, color: t.primary),
                Expanded(
                  child: Text(
                    copy.shareholderListing,
                    style: text.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: t.ink,
                    ),
                  ),
                ),
              ],
            ),
            if (terms.depositWaived) ...[
              Text(copy.dealBrokerDepositWaived, style: text.bodySmall),
              if (terms.standInCents != null)
                Text(
                  copy.treasuryStandInUsd(formatCents(terms.standInCents!)),
                  style: text.bodySmall?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              if (terms.standInBps != null)
                Text(
                  copy.standInShareOfFunding(_bpsPercent(terms.standInBps!)),
                  style: text.bodySmall?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
            ],
            if (terms.shareholderShareBps != null &&
                terms.reserveShareBps != null)
              Text(
                copy.shareholderReserveSplit(
                  _bpsPercent(terms.shareholderShareBps!),
                  _bpsPercent(terms.reserveShareBps!),
                ),
                style: text.bodySmall?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
