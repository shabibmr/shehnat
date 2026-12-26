part of '../journey_page.dart';

class ShipmentCollectionView extends StatelessWidget {
  const ShipmentCollectionView({
    super.key,
    required this.collection,
    this.hideZero = false,
  });
  final ShipmentCollection? collection;

  /// Leaves out amounts that are zero.
  final bool hideZero;

  @override
  Widget build(BuildContext context) {
    final value = collection;
    if (value == null) {
      return Text(InvestorStrings.of(context).collectionInformationUnavailable);
    }
    final t = ShehnatTokens.of(context);
    final text = Theme.of(context).textTheme;
    final copy = InvestorStrings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: ShehnatSpace.space1,
      children: [
        const SizedBox(height: 4),
        DecoratedBox(
          decoration: BoxDecoration(
            color: t.surfaceSubtle,
            borderRadius: BorderRadius.circular(ShehnatRadius.control),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: ShehnatSpace.space2,
              runSpacing: 4,
              children: [
                Text(
                  copy.collectionStatus(value.label),
                  style: text.labelMedium?.copyWith(
                    color: t.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  copy.collectionClosed(value.closed ? copy.yes : copy.no),
                  style: text.labelMedium?.copyWith(color: t.inkMuted),
                ),
              ],
            ),
          ),
        ),
        ShehnatMetricGroup(
          inline: true,
          items: [
            if (_shown(value.expectedSaleCents))
              ShehnatDisplayValue(
                copy.infoExpectedShipmentSale,
                usdFromCents(value.expectedSaleCents!),
                numeric: true,
              ),
            if (_shown(value.invoiceAmountCents))
              ShehnatDisplayValue(
                copy.infoConfirmedShipmentInvoice,
                usdFromCents(value.invoiceAmountCents!),
                numeric: true,
              ),
            if (_shown(value.receivedCents))
              ShehnatDisplayValue(
                copy.infoRecordedShipmentReceipts,
                usdFromCents(value.receivedCents!),
                numeric: true,
              ),
            if (_shown(value.approvedShortfallCents))
              ShehnatDisplayValue(
                copy.infoApprovedShipmentShortfall,
                usdFromCents(value.approvedShortfallCents!),
                numeric: true,
              ),
            if (_shown(value.outstandingCents))
              ShehnatDisplayValue(
                copy.infoOutstandingShipmentCollection,
                usdFromCents(value.outstandingCents!),
                numeric: true,
              ),
          ],
        ),
      ],
    );
  }

  bool _shown(String? cents) => cents != null && !(hideZero && cents == '0');
}
