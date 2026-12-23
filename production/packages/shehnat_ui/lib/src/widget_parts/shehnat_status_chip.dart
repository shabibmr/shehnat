part of '../components.dart';

class ShehnatStatusChip extends StatelessWidget {
  const ShehnatStatusChip({super.key, required this.status});
  final ShehnatStatus status;
  @override
  Widget build(BuildContext c) {
    final t = ShehnatTokens.of(c);
    final (color, icon) = switch (status) {
      ShehnatStatus.pending ||
      ShehnatStatus.inReview => (t.statusAttention, Icons.schedule_outlined),
      ShehnatStatus.approved ||
      ShehnatStatus.funded ||
      ShehnatStatus.completed ||
      ShehnatStatus.settled => (t.statusPositive, Icons.check_outlined),
      ShehnatStatus.failed => (t.statusNegative, Icons.close_outlined),
      ShehnatStatus.inTransit => (t.primary, Icons.arrow_forward_outlined),
      ShehnatStatus.cancelled => (t.lineStrong, Icons.close_outlined),
      _ => (t.lineStrong, Icons.remove_outlined),
    };
    return Semantics(
      label: 'Status: ${status.label}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(ShehnatRadius.control),
          border: Border.all(color: color),
        ),
        child: Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Icon(icon, size: 16, color: color),
            Text(
              status.label,
              style: Theme.of(c).textTheme.bodySmall?.copyWith(color: t.ink),
            ),
          ],
        ),
      ),
    );
  }
}
