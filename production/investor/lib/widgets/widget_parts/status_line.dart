part of '../shared.dart';

/// Status is the words in [label]. Colour only reinforces that word.
class StatusLine extends StatelessWidget {
  const StatusLine({
    super.key,
    required this.label,
    this.tone = StatusTone.neutral,
  });

  final String label;
  final StatusTone tone;

  @override
  Widget build(BuildContext context) {
    // Use readable foreground for all statuses; icons and explicit words
    // communicate tone without relying on low-contrast status colors.
    final t = ShehnatTokens.of(context);
    final (color,icon) = switch (tone) {
      StatusTone.neutral => (t.inkMuted,Icons.info_outline),
      StatusTone.success => (t.statusPositive,Icons.check_circle_outline),
      StatusTone.warning => (t.statusAttention,Icons.warning_amber_outlined),
      StatusTone.danger => (t.statusNegative,Icons.error_outline),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(
        liveRegion: true,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start,children:[
          ExcludeSemantics(child:Icon(icon,color:color,size:20)),
          const SizedBox(width:ShehnatSpace.space1),
          Expanded(child:Text(label,style:Theme.of(context).textTheme.bodyLarge?.copyWith(color:t.ink))),
        ]),
      ),
    );
  }
}
