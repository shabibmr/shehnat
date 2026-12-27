import 'package:shehnat_investor/widgets/gold_border.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// Accessible segmented tab control shared across detail screens.
class ShehnatSegmentedTabs extends StatelessWidget {
  const ShehnatSegmentedTabs({
    super.key,
    required this.tabs,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<({Key key, String label})> tabs;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final t = ShehnatTokens.of(context);
    final text = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.surfaceSubtle,
        borderRadius: BorderRadius.circular(12),
        border: Border.fromBorderSide(GoldBorders.of(context)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: LayoutBuilder(
          builder: (context, bounds) {
            Widget item(int i) {
              final tab = tabs[i];
              final selected = selectedIndex == i;
              return Semantics(
                button: true,
                selected: selected,
                child: Material(
                  color: selected ? t.surface : Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(9),
                    side: selected
                        ? BorderSide(color: t.line)
                        : BorderSide.none,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: tab.key,
                    onTap: () => onSelected(i),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: 48,
                        minWidth: 48,
                      ),
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          child: Text(
                            tab.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.labelLarge?.copyWith(
                              fontWeight: selected
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              color: selected ? t.ink : t.inkMuted,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }

            // Each tab's natural width, measured in the heavier selected
            // weight so that selecting a tab never moves the others.
            final natural = [
              for (final tab in tabs)
                () {
                  final painter = TextPainter(
                    text: TextSpan(
                      text: tab.label,
                      style: DefaultTextStyle.of(context).style.merge(
                        text.labelLarge?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                    textDirection: Directionality.of(context),
                    textScaler: MediaQuery.textScalerOf(context),
                    maxLines: 1,
                  )..layout();
                  final width = painter.width.ceilToDouble() + 2 * 10;
                  painter.dispose();
                  return width < 48 ? 48.0 : width;
                }(),
            ];
            final spare =
                bounds.maxWidth -
                2 * (tabs.length - 1) -
                natural.fold(0.0, (sum, width) => sum + width);

            // Too many or too long for the bar: keep every label whole.
            if (spare < 0) {
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  spacing: 2,
                  children: [
                    for (var i = 0; i < tabs.length; i++)
                      SizedBox(width: natural[i], child: item(i)),
                  ],
                ),
              );
            }
            // They fit, so they fill the bar: equal widths where the longest
            // label allows, otherwise the spare room is shared out.
            final share =
                (bounds.maxWidth - 2 * (tabs.length - 1)) / tabs.length;
            final equal = natural.every((width) => width <= share);
            return Row(
              spacing: 2,
              children: [
                for (var i = 0; i < tabs.length; i++)
                  if (equal)
                    Expanded(child: item(i))
                  else
                    SizedBox(
                      width: natural[i] + spare / tabs.length,
                      child: item(i),
                    ),
              ],
            );
          },
        ),
      ),
    );
  }
}
