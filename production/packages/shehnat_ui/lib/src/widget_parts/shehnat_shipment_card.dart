part of '../components.dart';

class ShehnatShipmentCard extends StatelessWidget {
  const ShehnatShipmentCard({
    super.key,
    required this.reference,
    required this.commodity,
    required this.origin,
    required this.destination,
    required this.status,
    required this.targetAmount,
    required this.currency,
    required this.asOf,
    required this.participation,
    this.onOpen,
  });
  final String reference,
      commodity,
      origin,
      destination,
      targetAmount,
      currency,
      asOf,
      participation;
  final ShehnatStatus status;
  final VoidCallback? onOpen;
  @override
  Widget build(BuildContext c) => ShehnatPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          reference,
          style: Theme.of(c).textTheme.bodySmall
              ?.copyWith(color: ShehnatTokens.of(c).accentText),
        ),
        const SizedBox(height: 8),
        Text(commodity, style: Theme.of(c).textTheme.titleLarge),
        const SizedBox(height: 8),
        ShehnatStatusChip(status: status),
        const SizedBox(height: 16),
        Text('$origin → $destination'),
        const SizedBox(height: 16),
        Text('Target amount · $asOf', style: Theme.of(c).textTheme.bodySmall),
        Text(
          _displayMoney(currency, targetAmount),
          style: _numberStyle(c),
          textDirection: TextDirection.ltr,
        ),
        const SizedBox(height: 8),
        Text('Participation: $participation'),
        if (onOpen != null) ...[
          const SizedBox(height: 16),
          ShehnatButton(
            label: 'View shipment',
            onPressed: onOpen,
            variant: ShehnatButtonVariant.secondary,
          ),
        ],
      ],
    ),
  );
}
