part of '../semantic_information.dart';

/// A semantic heading; no implied action or synthetic count.
class ShehnatSectionHeader extends StatelessWidget {
  const ShehnatSectionHeader({
    super.key,
    required this.title,
    this.description,
    this.action,
  });
  final String title;
  final String? description;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Semantics(
        header: true,
        child: ShehnatFitText(
          title,
          style: Theme.of(context).textTheme.titleLarge,
        ),
      ),
      if (description != null) ...[
        const SizedBox(height: ShehnatSpace.space1),
        Text(description!),
      ],
      if (action != null) ...[
        const SizedBox(height: ShehnatSpace.space1),
        action!,
      ],
    ],
  );
}
