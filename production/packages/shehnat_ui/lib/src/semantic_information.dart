import 'fit_text.dart';

import 'package:material_ui/material_ui.dart';

import 'components.dart';
import 'tokens.dart';

/// Already localized, authoritative display copy. Never parses, rounds,
/// calculates or adds a sign/currency to a supplied value.
@immutable
class ShehnatDisplayValue {
  const ShehnatDisplayValue(
    this.label,
    this.value, {
    this.numeric = false,
    this.metadata,
    this.total = false,
  });
  final String label, value;
  final String? metadata;
  final bool numeric, total;
}

Color _readableMuted(ShehnatTokens t, Color background) {
  final a = t.inkMuted.computeLuminance();
  final b = background.computeLuminance();
  final ratio = a >= b ? (a + .05) / (b + .05) : (b + .05) / (a + .05);
  return ratio >= 4.5 ? t.inkMuted : t.ink;
}

class _DisplayValue extends StatelessWidget {
  const _DisplayValue(this.item, {this.hero = false});
  final ShehnatDisplayValue item;
  final bool hero;
  @override
  Widget build(BuildContext context) {
    final t = ShehnatTokens.of(context);
    final theme = Theme.of(context).textTheme;
    return ShehnatFitText(
      item.value,
      textDirection: item.numeric ? TextDirection.ltr : null,
      style:
          (hero
                  ? theme.headlineMedium
                  : item.total
                  ? theme.titleLarge
                  : theme.titleMedium)
              ?.copyWith(
                color: t.ink,
                fontWeight: FontWeight.w600,
                fontFeatures: item.numeric
                    ? const [FontFeature.tabularFigures()]
                    : null,
              ),
    );
  }
}

/// A semantic heading; no implied action or synthetic count.
class ShehnatSectionHeader extends StatelessWidget {
  const ShehnatSectionHeader({
    super.key,
    required this.title,
    this.description,
    this.action,
  });
  final String title;
  final String? description;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Semantics(
        header: true,
        child: ShehnatFitText(
          title,
          style: Theme.of(context).textTheme.titleLarge,
        ),
      ),
      if (description != null) ...[
        const SizedBox(height: ShehnatSpace.space1),
        Text(description!),
      ],
      if (action != null) ...[
        const SizedBox(height: ShehnatSpace.space1),
        action!,
      ],
    ],
  );
}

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

/// Main metric and related figures; metadata must be supplied by the caller.
class ShehnatSummaryCard extends StatelessWidget {
  const ShehnatSummaryCard({
    super.key,
    required this.title,
    required this.primary,
    this.metrics = const [],
    this.metadata = const [],
  });
  final String title;
  final ShehnatDisplayValue primary;
  final List<ShehnatDisplayValue> metrics;
  final List<String> metadata;
  @override
  Widget build(BuildContext context) => ShehnatPanel(
    title: title,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(primary.label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 4),
        _DisplayValue(primary, hero: true),
        if (primary.metadata != null) Text(primary.metadata!),
        if (metrics.isNotEmpty) ...[
          const SizedBox(height: ShehnatSpace.space2),
          const Divider(),
          const SizedBox(height: ShehnatSpace.space1),
          ShehnatMetricGroup(items: metrics),
        ],
        for (final line in metadata) ...[
          const SizedBox(height: ShehnatSpace.space1),
          Text(line, style: Theme.of(context).textTheme.bodySmall),
        ],
      ],
    ),
  );
}

class _InformationRow extends StatelessWidget {
  const _InformationRow(this.item);
  final ShehnatDisplayValue item;
  @override
  Widget build(BuildContext context) {
    final t = ShehnatTokens.of(context);
    final label = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ShehnatFitText(
          item.label,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: item.total ? t.ink : _readableMuted(t, t.surface),
            fontWeight: item.total ? FontWeight.w600 : null,
          ),
        ),
        if (item.metadata != null)
          ShehnatFitText(
            item.metadata!,
            style: Theme.of(context).textTheme.bodySmall,
          ),
      ],
    );
    final value = _DisplayValue(item);
    return Container(
      decoration: item.total
          ? BoxDecoration(
              border: Border(top: BorderSide(color: t.lineStrong)),
            )
          : null,
      padding: const EdgeInsets.symmetric(vertical: ShehnatSpace.space1),
      child: LayoutBuilder(
        builder: (context, bounds) {
          if (bounds.maxWidth < 300 ||
              MediaQuery.textScalerOf(context).scale(16) > 22) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [label, const SizedBox(height: 4), value],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: label),
              const SizedBox(width: ShehnatSpace.space2),
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: value,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// One group of readable facts. No individual cards or parsing.
class ShehnatDetailSection extends StatelessWidget {
  const ShehnatDetailSection({
    super.key,
    required this.title,
    required this.items,
  });
  final String title;
  final List<ShehnatDisplayValue> items;
  @override
  Widget build(BuildContext context) => ShehnatPanel(
    title: title,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const Divider(height: 1),
          _InformationRow(items[i]),
        ],
      ],
    ),
  );
}

/// Financial presentation only. All signed amounts, totals, source and scope
/// are provided by the feature. Reuses the existing panel and token system.
class ShehnatFinancialBreakdown extends StatelessWidget {
  const ShehnatFinancialBreakdown({
    super.key,
    required this.title,
    required this.rows,
    this.metadata = const [],
  });
  final String title;
  final List<ShehnatDisplayValue> rows;
  final List<String> metadata;
  @override
  Widget build(BuildContext context) => ShehnatPanel(
    title: title,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final row in rows) _InformationRow(row),
        for (final line in metadata) ...[
          const SizedBox(height: ShehnatSpace.space1),
          Text(line, style: Theme.of(context).textTheme.bodySmall),
        ],
      ],
    ),
  );
}

/// A recorded event, not a command. Status and signed amount remain distinct.
class ShehnatTransactionTile extends StatelessWidget {
  const ShehnatTransactionTile({
    super.key,
    required this.title,
    required this.amount,
    this.timestamp,
    this.reference,
    this.status,
  });
  final String title, amount;
  final String? timestamp, reference;
  final Widget? status;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: ShehnatSpace.space1),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _InformationRow(
          ShehnatDisplayValue(
            title,
            amount,
            numeric: true,
            metadata: timestamp,
          ),
        ),
        if (status != null) status!,
        if (reference != null)
          SelectableText(
            reference!,
            style: Theme.of(context).textTheme.bodySmall,
          ),
      ],
    ),
  );
}

/// Receipt identity is explicit. No default success state or inferred receipt.
class ShehnatReceiptCard extends StatelessWidget {
  const ShehnatReceiptCard({
    super.key,
    required this.title,
    required this.amount,
    this.referenceLabel,
    this.reference,
    required this.status,
    this.details = const [],
  });
  final String title;
  final String? referenceLabel, reference;
  final ShehnatDisplayValue amount;
  final Widget status;
  final List<ShehnatDisplayValue> details;
  @override
  Widget build(BuildContext context) => ShehnatPanel(
    title: title,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        status,
        const SizedBox(height: ShehnatSpace.space1),
        Text(amount.label),
        _DisplayValue(amount, hero: true),
        if (amount.metadata != null) Text(amount.metadata!),
        const Divider(),
        for (final detail in details) _InformationRow(detail),
        if (referenceLabel != null)
          Text(referenceLabel!, style: Theme.of(context).textTheme.bodySmall),
        if (reference != null) SelectableText(reference!),
      ],
    ),
  );
}
