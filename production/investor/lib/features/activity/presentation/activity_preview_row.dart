import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// One recent event: what and when at the start, any amount at the end.
class ActivityPreviewRow extends StatelessWidget {
  const ActivityPreviewRow({
    super.key,
    required this.title,
    required this.time,
    required this.onTap,
    this.amount,
  });
  final String title, time;
  final String? amount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = ShehnatTokens.of(context);
    final text = Theme.of(context).textTheme;
    final stacked =
        MediaQuery.sizeOf(context).width < 360 ||
        MediaQuery.textScalerOf(context).scale(16) > 22;
    // An amount stays on one line, shrinking only if it would not fit.
    final value = amount == null
        ? null
        : ShehnatFitText(
            amount!,
            textDirection: TextDirection.ltr,
            style: text.labelLarge?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          );
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: ShehnatSpace.space1),
          child: LayoutBuilder(
            builder: (context, bounds) => Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title),
                      Text(
                        time,
                        style: text.bodySmall?.copyWith(color: t.inkMuted),
                      ),
                      if (stacked) ?value,
                    ],
                  ),
                ),
                if (!stacked && value != null)
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: bounds.maxWidth * .55,
                    ),
                    child: value,
                  ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
