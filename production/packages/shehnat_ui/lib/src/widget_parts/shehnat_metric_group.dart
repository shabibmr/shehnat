part of '../semantic_information.dart';

/// Related metrics share one surface. Natural heights and directional layout
/// avoid truncating long amounts and translated labels.
class ShehnatMetricGroup extends StatelessWidget {
  const ShehnatMetricGroup({
    super.key,
    required this.items,
    this.maxColumns = 3,
    this.minimumCellWidth = 148,
    this.centered = false,
  }) : assert(maxColumns > 0),
       assert(minimumCellWidth > 0);
  final List<ShehnatDisplayValue> items;
  final int maxColumns;
  final double minimumCellWidth;
  final bool centered;
  @override
  Widget build(BuildContext context) {
    final t = ShehnatTokens.of(context);
    final labelStyle = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: _readableMuted(t, t.surface));
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = ShehnatSpace.space2;
        final width = constraints.maxWidth;
        final largeText = MediaQuery.textScalerOf(context).scale(16) > 22;
        final columns = !width.isFinite || largeText
            ? 1
            : ((width + gap) / (minimumCellWidth + gap))
                  .floor()
                  .clamp(1, maxColumns)
                  .toInt();
        final cell = width.isFinite
            ? (width - gap * (columns - 1)) / columns
            : null;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final item in items)
              SizedBox(
                width: cell,
                child: Semantics(
                  container: true,
                  child: Column(
                    crossAxisAlignment: centered
                        ? CrossAxisAlignment.center
                        : CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ShehnatFitText(item.label, style: labelStyle),
                      const SizedBox(height: 4),
                      _DisplayValue(item),
                      if (item.metadata != null)
                        ShehnatFitText(item.metadata!, style: labelStyle),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
