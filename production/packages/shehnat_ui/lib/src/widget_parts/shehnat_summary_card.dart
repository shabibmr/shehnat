part of '../semantic_information.dart';

/// Main metric and related figures; metadata must be supplied by the caller.
class ShehnatSummaryCard extends StatelessWidget {
  const ShehnatSummaryCard({
    super.key,
    required this.title,
    required this.primary,
    this.metrics = const [],
    this.metadata = const [],
  });
  final String title;
  final ShehnatDisplayValue primary;
  final List<ShehnatDisplayValue> metrics;
  final List<String> metadata;
  @override
  Widget build(BuildContext context) => ShehnatPanel(
    title: title,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(primary.label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 4),
        _DisplayValue(primary, hero: true),
        if (primary.metadata != null) Text(primary.metadata!),
        if (metrics.isNotEmpty) ...[
          const SizedBox(height: ShehnatSpace.space2),
          const Divider(),
          const SizedBox(height: ShehnatSpace.space1),
          ShehnatMetricGroup(items: metrics),
        ],
        for (final line in metadata) ...[
          const SizedBox(height: ShehnatSpace.space1),
          Text(line, style: Theme.of(context).textTheme.bodySmall),
        ],
      ],
    ),
  );
}
