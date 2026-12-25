part of '../components.dart';

/// Visual-only funding progress. The host supplies the authoritative percentage
/// in basis points (6400 = 64%). Missing or invalid data is never shown as zero.
class ShehnatFundingProgress extends StatelessWidget {
  const ShehnatFundingProgress({
    super.key,
    required this.basisPoints,
    required this.label,
    required this.unavailableLabel,
    this.percentLabel,
  });

  final int? basisPoints;
  final String label, unavailableLabel;

  /// When given, the bar comes first with only this text centred beneath it.
  final String Function(String percent)? percentLabel;

  @override
  Widget build(BuildContext context) {
    final t = ShehnatTokens.of(context);
    final points = basisPoints;
    if (points == null || points < 0 || points > 10000) {
      return ShehnatCallout(
        lead: label,
        message: unavailableLabel,
        tone: ShehnatCalloutTone.attention,
      );
    }
    final whole = points ~/ 100;
    final remainder = points % 100;
    final percent = remainder == 0
        ? '$whole%'
        : '$whole.${remainder.toString().padLeft(2, '0')}%';
    final bar = LinearProgressIndicator(
      value: points / 10000,
      minHeight: 8,
      color: t.primary,
      backgroundColor: t.surfaceSubtle,
      borderRadius: BorderRadius.circular(ShehnatRadius.control),
    );
    return Semantics(
      label: '$label: $percent',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: percentLabel != null
            ? [
                // One text line tall, so the bar lines up with text beside it.
                SizedBox(
                  height: MediaQuery.textScalerOf(context).scale(20),
                  child: Center(child: bar),
                ),
                Text(
                  percentLabel!(percent),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ]
            : [
                Wrap(
                  spacing: ShehnatSpace.space1,
                  children: [
                    Text(label),
                    Text(
                      percent,
                      style: _numberStyle(context),
                      textDirection: TextDirection.ltr,
                    ),
                  ],
                ),
                const SizedBox(height: ShehnatSpace.space1),
                bar,
              ],
      ),
    );
  }
}
