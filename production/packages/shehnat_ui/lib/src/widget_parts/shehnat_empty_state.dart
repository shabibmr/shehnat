part of '../components.dart';

class ShehnatEmptyState extends StatelessWidget {
  const ShehnatEmptyState({
    super.key,
    required this.title,
    this.body,
    this.action,
    this.illustration = ShehnatArt.container,
  });
  final String title;
  final String? body;
  final Widget? action;
  final ShehnatArt? illustration;
  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (illustration == null)
          Icon(
            Icons.inbox_outlined,
            size: 32,
            color: ShehnatTokens.of(c).primary,
          )
        else
          ShehnatIllustration(illustration!, size: 72),
        const SizedBox(height: 16),
        Text(
          title,
          style: Theme.of(c).textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
        if (body != null) ...[
          const SizedBox(height: 8),
          Text(body!, textAlign: TextAlign.center),
        ],
        if (action != null) ...[const SizedBox(height: 16), action!],
      ],
    ),
  );
}
