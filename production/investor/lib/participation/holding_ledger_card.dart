import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// A titled card of label and amount rows. With [columns], each row carries one
/// amount under each heading. [children] follow the rows.
class HoldingLedgerCard extends StatelessWidget {
  const HoldingLedgerCard({
    super.key,
    required this.title,
    this.columns = const [],
    this.rows = const [],
    this.children = const [],
  });
  final String title;
  final List<String> columns;
  final List<(String, List<String>)> rows;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = ShehnatTokens.of(context);
    final text = Theme.of(context).textTheme;
    final muted = text.bodySmall?.copyWith(color: t.inkMuted);
    final figure = text.bodyMedium?.copyWith(
      color: t.ink,
      fontWeight: FontWeight.w600,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Material(
      color: t.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ShehnatRadius.card),
        side: BorderSide(color: t.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: LayoutBuilder(
          builder: (context, bounds) {
            final stacked =
                bounds.maxWidth < 280 ||
                MediaQuery.textScalerOf(context).scale(16) > 22;
            Widget line(String label, List<String> values, TextStyle? style) {
              if (stacked) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (label.isNotEmpty) Text(label, style: muted),
                    for (final (i, value) in values.indexed)
                      Text(
                        columns.isEmpty ? value : '${columns[i]} $value',
                        style: style,
                      ),
                  ],
                );
              }
              return Row(
                spacing: ShehnatSpace.space1,
                children: [
                  Expanded(flex: 4, child: Text(label, style: muted)),
                  for (final value in values)
                    if (values.length == 1)
                      Text(value, textAlign: TextAlign.end, style: style)
                    else
                      Expanded(
                        flex: 3,
                        child: Text(value, textAlign: TextAlign.end, style: style),
                      ),
                ],
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: text.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: ShehnatSpace.space1),
                if (columns.isNotEmpty && !stacked) line('', columns, muted),
                for (final (index, (label, values)) in rows.indexed) ...[
                  if (index > 0)
                    Divider(height: 1, color: t.line.withValues(alpha: 0.5)),
                  MergeSemantics(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: line(label, values, figure),
                    ),
                  ),
                ],
                ...children,
              ],
            );
          },
        ),
      ),
    );
  }
}
