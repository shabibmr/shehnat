part of '../journey_page.dart';

/// One line per item. Units differ, so quantities are never totalled.
class QuantityLines extends StatelessWidget {
  const QuantityLines(this.quantities, {super.key});
  final ListingQuantities quantities;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (quantities.shipments.isEmpty) Text(copy.noQuantitiesRecorded),
        for (final shipment in quantities.shipments) ...[
          const SizedBox(height: ShehnatSpace.space1),
          Semantics(
            header: true,
            child: Text(
              copy.shipmentNumber('${shipment.number}'),
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
          if (shipment.items.isEmpty)
            Text(copy.noQuantitiesRecordedForThisShipment),
          for (final item in shipment.items)
            Text('${shownQuantity(item.quantity)} ${item.unit}'),
        ],
      ],
    );
  }
}
