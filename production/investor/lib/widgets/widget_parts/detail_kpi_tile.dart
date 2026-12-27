part of '../shared.dart';

/// Bordered KPI tile with label top-start and value bottom-end, or both on one
/// [side].
class DetailKpiTile extends StatelessWidget {
  const DetailKpiTile(
    this.label,
    this.value, {
    super.key,
    this.numeric = true,
    this.side,
    this.shrinkValue = false,
  }) : child = null;

  /// A value that reads its own data, shown where the text would be.
  const DetailKpiTile.child(this.label, Widget this.child, {super.key})
    : value = '',
      numeric = false,
      side = null,
      shrinkValue = false;

  /// Keeps a long amount on one line in a narrow tile.
  final bool shrinkValue;

  final String label;
  final String value;
  final Widget? child;
  final bool numeric;
  final AlignmentDirectional? side;

  @override
  Widget build(BuildContext context) {
    final t = ShehnatTokens.of(context);
    final text = Theme.of(context).textTheme;
    return MergeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.fromBorderSide(GoldBorders.of(context)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            spacing: 6,
            children: [
              Align(
                alignment: side ?? AlignmentDirectional.centerStart,
                child: Text(
                  label,
                  style: text.labelMedium?.copyWith(color: t.inkMuted),
                ),
              ),
              Align(
                alignment: side ?? AlignmentDirectional.centerEnd,
                child: child ?? _fit(Text(
                  value,
                  textAlign: side == AlignmentDirectional.centerStart
                      ? TextAlign.start
                      : TextAlign.end,
                  textDirection: numeric ? TextDirection.ltr : null,
                  style: text.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: t.ink,
                    fontFeatures:
                        numeric ? const [FontFeature.tabularFigures()] : null,
                  ),
                )),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fit(Widget value) => shrinkValue
      ? FittedBox(fit: BoxFit.scaleDown, child: value)
      : value;
}
