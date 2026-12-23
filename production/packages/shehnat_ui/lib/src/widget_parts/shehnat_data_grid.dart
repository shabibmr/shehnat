part of '../information.dart';

/// Natural-height, responsive facts. No fixed-height metric cells or truncated
/// amounts. At large text and narrow constraints, every item spans the width.
class ShehnatDataGrid extends StatelessWidget {
  const ShehnatDataGrid({super.key, required this.children, this.maxColumns = 3});
  final List<Widget> children;
  final int maxColumns;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, bounds) {
    final wideText = MediaQuery.textScalerOf(context).scale(16) > 22;
    final available = bounds.maxWidth;
    if (!available.isFinite) {
      return Column(mainAxisSize: MainAxisSize.min, children: children);
    }
    final desired = wideText || available < 460 ? 1 : available < 740 ? 2 : 3;
    final columns = desired.clamp(1, maxColumns).toInt();
    final width = (available - (columns - 1) * ShehnatSpace.space1) / columns;
    return Wrap(spacing: ShehnatSpace.space1, runSpacing: ShehnatSpace.space1,
      children: [for (final child in children) SizedBox(width: width, child: child)]);
  });
}
