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
        border: Border.all(color: t.line),
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: LayoutBuilder(
          builder: (context, bounds) {
            final largeText = MediaQuery.textScalerOf(context).scale(16) > 22;
            final scroll =
                tabs.length > 3 ||
                largeText ||
                bounds.maxWidth < tabs.length * 92;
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

            if (scroll) {
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  spacing: 2,
                  children: [
                    for (var i = 0; i < tabs.length; i++) item(i),
                  ],
                ),
              );
            }
            return Row(
              spacing: 2,
              children: [
                for (var i = 0; i < tabs.length; i++) Expanded(child: item(i)),
              ],
            );
          },
        ),
      ),
    );
  }
}
