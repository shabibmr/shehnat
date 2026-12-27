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
    this.inline = false,
    this.valueEndAligned = false,
  }) : assert(maxColumns > 0),
       assert(minimumCellWidth > 0);
  final List<ShehnatDisplayValue> items;
  final int maxColumns;
  final double minimumCellWidth;
  final bool centered;

  /// One ruled row per item, label first and value at the end. Falls back to
  /// label above value at large text sizes.
  final bool inline;

  /// In grid mode, aligns the label at the start and the value at the end.
  final bool valueEndAligned;

  Widget _row(BuildContext context, ShehnatDisplayValue item, TextStyle? style) {
    final t = ShehnatTokens.of(context);
    final stacked = MediaQuery.textScalerOf(context).scale(16) > 22;
    final label = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(item.label, style: style),
        if (item.metadata != null) Text(item.metadata!, style: style),
      ],
    );
    // Words in place of a figure read at label size.
    final Widget value = item.numeric
        ? _DisplayValue(item)
        : Text(
            item.value,
            textAlign: stacked ? TextAlign.start : TextAlign.end,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(color: t.ink),
          );
    final chevron = item.onTap == null
        ? null
        : Icon(Icons.chevron_right, size: 20, color: t.ink);
    final row = ConstrainedBox(
      constraints: BoxConstraints(minHeight: item.onTap == null ? 40 : 48),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: stacked
            ? Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [label, value],
                    ),
                  ),
                  ?chevron,
                ],
              )
            : LayoutBuilder(
                builder: (context, bounds) => Row(
                  children: [
                    Expanded(child: label),
                    const SizedBox(width: ShehnatSpace.space1),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: bounds.maxWidth * .62,
                      ),
                      child: value,
                    ),
                    ?chevron,
                  ],
                ),
              ),
      ),
    );
    return Semantics(
      container: true,
      button: item.onTap != null,
      hint: item.actionLabel,
      child: item.onTap == null
          ? row
          : Tooltip(
              message: item.actionLabel ?? item.label,
              child: InkWell(onTap: item.onTap, child: row),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = ShehnatTokens.of(context);
    final labelStyle = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: _readableMuted(t, t.surface));
    if (inline) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, item) in items.indexed) ...[
            if (index > 0)
              Divider(height: 1, color: t.line.withValues(alpha: .4)),
            _row(context, item, labelStyle),
          ],
        ],
      );
    }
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
                    crossAxisAlignment: valueEndAligned
                        ? CrossAxisAlignment.stretch
                        : centered
                        ? CrossAxisAlignment.center
                        : CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (valueEndAligned) ...[
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: ShehnatFitText(item.label, style: labelStyle),
                        ),
                        const SizedBox(height: 6),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: _DisplayValue(item),
                        ),
                        if (item.metadata != null)
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: ShehnatFitText(
                              item.metadata!,
                              style: labelStyle,
                            ),
                          ),
                      ] else ...[
                        ShehnatFitText(item.label, style: labelStyle),
                        const SizedBox(height: 4),
                        _DisplayValue(item),
                        if (item.metadata != null)
                          ShehnatFitText(item.metadata!, style: labelStyle),
                      ],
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
