part of '../journey_page.dart';

/// One line per item. Units differ, so quantities are never totalled.
class QuantityLines extends StatelessWidget {
  const QuantityLines(this.quantities, {super.key, this.unitsOnly = false});
  final ListingQuantities quantities;

  /// Only each quantity and its unit, without shipment headings.
  final bool unitsOnly;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    if (unitsOnly) {
      final lines = [
        for (final shipment in quantities.shipments)
          for (final item in shipment.items)
            '${shownQuantity(item.quantity)} ${item.unit}',
      ];
      return Text(lines.isEmpty ? '—' : lines.join('\n'));
    }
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
