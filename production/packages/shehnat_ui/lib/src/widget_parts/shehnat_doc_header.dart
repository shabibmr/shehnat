part of '../components.dart';

class ShehnatDocHeader extends StatelessWidget {
  const ShehnatDocHeader({
    super.key,
    required this.title,
    this.eyebrow,
    this.subtitle,
    this.meta,
    this.running = false,
  });
  final String title;
  final String? eyebrow, subtitle, meta;
  final bool running;
  @override
  Widget build(BuildContext c) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (eyebrow != null)
        Text(
          eyebrow!,
          style: Theme.of(c).textTheme.labelSmall
              ?.copyWith(color: ShehnatTokens.of(c).accentText),
        ),
      Text(
        title,
        style: running
            ? Theme.of(c).textTheme.titleMedium
            : Theme.of(c).textTheme.headlineSmall,
      ),
      if (subtitle != null) Text(subtitle!),
      if (meta != null) Text(meta!, style: Theme.of(c).textTheme.bodySmall),
    ],
  );
}
