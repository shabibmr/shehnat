part of '../journey_page.dart';

class ShipmentQuantitiesPanel extends StatelessWidget {
  const ShipmentQuantitiesPanel({super.key, required this.listingId, this.versionId});
  final String listingId;
  final String? versionId;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    return InvestorCompactPanel(
      title: copy.shipmentQuantities,
      child: InvestorReadView(
        quietForKyc: versionId != null,
        bloc: context.watch<FinancialScope>().quantities(
          listingId,
          versionId: versionId,
        ),
        builder: QuantityLines.new,
      ),
    );
  }
}
