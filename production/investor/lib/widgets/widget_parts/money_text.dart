part of '../shared.dart';

class MoneyText extends StatelessWidget {
  const MoneyText({super.key, required this.cents, this.style});

  final String cents;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final shown = _shown(cents, InvestorStrings.of(context).amountUnavailable);
    return Text(shown,textDirection:TextDirection.ltr,style:(style ?? Theme.of(context).textTheme.bodyLarge)?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]));
  }
}
