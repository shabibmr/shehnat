part of '../semantic_information.dart';

/// Receipt identity is explicit. No default success state or inferred receipt.
class ShehnatReceiptCard extends StatelessWidget {
  const ShehnatReceiptCard({
    super.key,
    required this.title,
    required this.amount,
    this.referenceLabel,
    this.reference,
    required this.status,
    this.details = const [],
  });
  final String title;
  final String? referenceLabel, reference;
  final ShehnatDisplayValue amount;
  final Widget status;
  final List<ShehnatDisplayValue> details;
  @override
  Widget build(BuildContext context) => ShehnatPanel(
    title: title,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        status,
        const SizedBox(height: ShehnatSpace.space1),
        Text(amount.label),
        _DisplayValue(amount, hero: true),
        if (amount.metadata != null) Text(amount.metadata!),
        const Divider(),
        for (final detail in details) _InformationRow(detail),
        if (referenceLabel != null)
          Text(referenceLabel!, style: Theme.of(context).textTheme.bodySmall),
        if (reference != null)
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: SelectableText(reference!),
          ),
      ],
    ),
  );
}
