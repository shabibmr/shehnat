part of '../components.dart';

/// Visual-only funding progress. The host supplies the authoritative percentage
/// in basis points (6400 = 64%). Missing or invalid data is never shown as zero.
class ShehnatFundingProgress extends StatelessWidget {
  const ShehnatFundingProgress({
    super.key,
    required this.basisPoints,
    required this.label,
    required this.unavailableLabel,
  });

  final int? basisPoints;
  final String label, unavailableLabel;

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
    return Semantics(
      label: '$label: $percent',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
          LinearProgressIndicator(
            value: points / 10000,
            minHeight: 8,
            color: t.primary,
            backgroundColor: t.surfaceSubtle,
            borderRadius: BorderRadius.circular(ShehnatRadius.control),
          ),
        ],
      ),
    );
  }
}
