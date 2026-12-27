part of '../shared.dart';

/// Bordered KPI tile with label top-start and value bottom-end.
class DetailKpiTile extends StatelessWidget {
  const DetailKpiTile(
    this.label,
    this.value, {
    super.key,
    this.numeric = true,
  });

  final String label;
  final String value;
  final bool numeric;

  @override
  Widget build(BuildContext context) {
    final t = ShehnatTokens.of(context);
    final text = Theme.of(context).textTheme;
    return MergeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: t.line),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            spacing: 6,
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  label,
                  style: text.labelMedium?.copyWith(color: t.inkMuted),
                ),
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  textDirection: numeric ? TextDirection.ltr : null,
                  style: text.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: t.ink,
                    fontFeatures:
                        numeric ? const [FontFeature.tabularFigures()] : null,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
