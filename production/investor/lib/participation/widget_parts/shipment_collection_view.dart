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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Text(InvestorStrings.of(context).collectionStatus(value.label)),
        Text(
          InvestorStrings.of(context).collectionClosed(
            value.closed
                ? InvestorStrings.of(context).yes
                : InvestorStrings.of(context).no,
          ),
        ),
        ShehnatMetricGroup(
          minimumCellWidth: 136,
          maxColumns: 2,
          items: [
            if (_shown(value.expectedSaleCents))
              ShehnatDisplayValue(
                InvestorStrings.of(context).infoExpectedShipmentSale,
                usdFromCents(value.expectedSaleCents!),
                numeric: true,
              ),
            if (_shown(value.invoiceAmountCents))
              ShehnatDisplayValue(
                InvestorStrings.of(context).infoConfirmedShipmentInvoice,
                usdFromCents(value.invoiceAmountCents!),
                numeric: true,
              ),
            if (_shown(value.receivedCents))
              ShehnatDisplayValue(
                InvestorStrings.of(context).infoRecordedShipmentReceipts,
                usdFromCents(value.receivedCents!),
                numeric: true,
              ),
            if (_shown(value.approvedShortfallCents))
              ShehnatDisplayValue(
                InvestorStrings.of(context).infoApprovedShipmentShortfall,
                usdFromCents(value.approvedShortfallCents!),
                numeric: true,
              ),
            if (_shown(value.outstandingCents))
              ShehnatDisplayValue(
                InvestorStrings.of(context).infoOutstandingShipmentCollection,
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
