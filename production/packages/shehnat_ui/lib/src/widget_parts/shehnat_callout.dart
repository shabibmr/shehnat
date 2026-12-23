part of '../components.dart';

class ShehnatCallout extends StatelessWidget {
  const ShehnatCallout({
    super.key,
    this.lead,
    required this.message,
    this.tone = ShehnatCalloutTone.info,
  });
  final String? lead;
  final String message;
  final ShehnatCalloutTone tone;
  @override
  Widget build(BuildContext c) {
    final t = ShehnatTokens.of(c);
    final (color, icon) = switch (tone) {
      ShehnatCalloutTone.info => (t.primary, Icons.info_outline),
      ShehnatCalloutTone.attention => (
        t.statusAttention,
        Icons.warning_amber_outlined,
      ),
      ShehnatCalloutTone.error => (t.statusNegative, Icons.error_outline),
      ShehnatCalloutTone.success => (
        t.statusPositive,
        Icons.check_circle_outline,
      ),
    };
    return Container(
      padding: const EdgeInsets.all(ShehnatSpace.space2),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(ShehnatRadius.control),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (lead != null)
                  Text(
                    lead!,
                    style: Theme.of(c).textTheme.labelLarge
                        ?.copyWith(color: t.ink),
                  ),
                Text(
                  message,
                  style: Theme.of(c).textTheme.bodyMedium
                      ?.copyWith(color: t.ink),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
