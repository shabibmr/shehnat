part of '../shared.dart';

class TransactionRow extends StatelessWidget {
  const TransactionRow({super.key, required this.transaction});

  final WalletTransaction transaction;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: LayoutBuilder(builder: (context, constraints) {
        final caption = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(transaction.kind),
          Text(transaction.postedAt, style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: ShehnatTokens.of(context).inkMuted)),
        ]);
        final amount = MoneyText(cents: transaction.amountCents);
        if (constraints.maxWidth < 340 || MediaQuery.textScalerOf(context).scale(16) > 22) {
          return Column(crossAxisAlignment: CrossAxisAlignment.start,
            children: [caption, const SizedBox(height: 8), amount]);
        }
        return Row(children: [Expanded(child: caption), const SizedBox(width: 12),
          Flexible(child: amount)]);
      }),
    );
  }
}
