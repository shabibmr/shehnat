part of '../shared.dart';

class FigureRow extends StatelessWidget {
  const FigureRow({super.key, required this.label, required this.cents});

  final String label;
  final String cents;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: LayoutBuilder(builder: (context, constraints) {
        final amount = MoneyText(cents: cents, style: Theme.of(context).textTheme.titleMedium);
        if (constraints.maxWidth < 340 || MediaQuery.textScalerOf(context).scale(16) > 22) {
          return Column(crossAxisAlignment: CrossAxisAlignment.start,
            children: [Text(label), const SizedBox(height: 8), amount]);
        }
        return Row(children: [Expanded(child: Text(label)), const SizedBox(width: 12),
          Flexible(child: amount)]);
      }),
    );
  }
}
