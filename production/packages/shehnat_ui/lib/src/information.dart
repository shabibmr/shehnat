import 'package:material_ui/material_ui.dart';
import 'tokens.dart';

/// Presentation only: receives the complete existing display string, never
/// interprets financial values or changes source, scope, sign or precision.
/// The first known copy separator receives a typographic distinction.
class ShehnatFact extends StatelessWidget {
  const ShehnatFact(this.text, {super.key, this.emphasis = false,
    this.separator = ' · ', this.value});
  final String text, separator;
  /// Optional separately provided value, for existing label/value contracts.
  final String? value;
  final bool emphasis;

  @override
  Widget build(BuildContext context) {
    final t = ShehnatTokens.of(context);
    final theme = Theme.of(context).textTheme;
    final background = emphasis ? t.surfaceSubtle : t.surface;
    final backgroundLuminance = background.computeLuminance();
    final mutedLuminance = t.inkMuted.computeLuminance();
    final contrast = backgroundLuminance >= mutedLuminance
        ? (backgroundLuminance + 0.05) / (mutedLuminance + 0.05)
        : (mutedLuminance + 0.05) / (backgroundLuminance + 0.05);
    // A small label must meet 4.5:1 on its actual surface in either theme.
    final labelColor = contrast >= 4.5 ? t.inkMuted : t.ink;
    final split = text.indexOf(separator);
    final label = split > 0 ? text.substring(0, split + separator.length) : '';
    final shown = split > 0 ? text.substring(split + separator.length) : text;
    return Semantics(container: true, child: Container(
      width: double.infinity,
      padding: emphasis ? const EdgeInsets.all(12) : const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: emphasis ? background : null,
        border: emphasis ? Border.all(color: t.lineStrong) : null,
        borderRadius: BorderRadius.circular(ShehnatRadius.card),
      ),
      child: value != null ? Column(crossAxisAlignment: CrossAxisAlignment.start,
        children: [Text(text, style: theme.bodySmall?.copyWith(color: labelColor)),
          const SizedBox(height: 4), Text(value!,
            style: (emphasis ? theme.titleLarge : theme.bodyLarge)?.copyWith(
              color: t.ink, fontFeatures: const [FontFeature.tabularFigures()], fontWeight: FontWeight.w600))])
        : Text.rich(TextSpan(children: [
        if (label.isNotEmpty) TextSpan(text: label,
          style: theme.bodySmall?.copyWith(color: labelColor)),
        TextSpan(text: shown, style: (emphasis ? theme.titleLarge : theme.bodyLarge)
          ?.copyWith(color: t.ink, fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()])),
      ]), softWrap: true),
    ));
  }
}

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
