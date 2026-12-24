part of '../semantic_information.dart';

/// A recorded event, not a command. Status and signed amount remain distinct.
class ShehnatTransactionTile extends StatelessWidget {
  const ShehnatTransactionTile({
    super.key,
    required this.title,
    required this.amount,
    this.timestamp,
    this.reference,
    this.status,
  });
  final String title, amount;
  final String? timestamp, reference;
  final Widget? status;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: ShehnatSpace.space1),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _InformationRow(
          ShehnatDisplayValue(
            title,
            amount,
            numeric: true,
            metadata: timestamp,
          ),
        ),
        if (status != null) status!,
        if (reference != null)
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: SelectableText(
              reference!,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
      ],
    ),
  );
}
