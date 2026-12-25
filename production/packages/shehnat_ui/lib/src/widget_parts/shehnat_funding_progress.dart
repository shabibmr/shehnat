part of '../components.dart';

/// Visual-only funding progress. The host supplies the authoritative percentage
/// in basis points (6400 = 64%). Missing or invalid data is never shown as zero.
class ShehnatFundingProgress extends StatelessWidget {
  const ShehnatFundingProgress({
    super.key,
    required this.basisPoints,
    required this.label,
    required this.unavailableLabel,
    this.title,
    this.percentLabel,
  });

  final int? basisPoints;
  final String label, unavailableLabel;

  /// With [title], it leads the line and [percentLabel] ends it.
  final String? title;
  final String Function(String percent)? percentLabel;

  @override
  Widget build(BuildContext context) {
    final t = ShehnatTokens.of(context);
    final points = basisPoints;
    if (points == null || points < 0 || points > 10000) {
      final callout = ShehnatCallout(
        lead: label,
        message: unavailableLabel,
        tone: ShehnatCalloutTone.attention,
      );
      if (title == null) return callout;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: ShehnatSpace.space1,
        children: [
          Text(title!, style: Theme.of(context).textTheme.labelLarge),
          callout,
        ],
      );
    }
    final whole = points ~/ 100;
    final remainder = points % 100;
    final percent = remainder == 0
        ? '$whole%'
        : '$whole.${remainder.toString().padLeft(2, '0')}%';
    return Semantics(
      label: title == null ? '$label: $percent' : '$title. $label: $percent',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: ShehnatSpace.space1,
              children: [
                Text(title!, style: Theme.of(context).textTheme.labelLarge),
                Text(
                  percentLabel?.call(percent) ?? percent,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ],
            )
          else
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
