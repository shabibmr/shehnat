import 'fit_text.dart';

import 'package:material_ui/material_ui.dart';

import 'components.dart';
import 'tokens.dart';

// Shareable widgets each live in a separately named part file.
part 'widget_parts/shehnat_section_header.dart';
part 'widget_parts/shehnat_metric_group.dart';
part 'widget_parts/shehnat_summary_card.dart';
part 'widget_parts/shehnat_detail_section.dart';
part 'widget_parts/shehnat_financial_breakdown.dart';
part 'widget_parts/shehnat_transaction_tile.dart';
part 'widget_parts/shehnat_receipt_card.dart';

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
    this.onTap,
    this.actionLabel,
  });
  final String label, value;
  final String? metadata;
  final bool numeric, total;

  /// Only an inline [ShehnatMetricGroup] row acts on these.
  final VoidCallback? onTap;
  final String? actionLabel;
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


