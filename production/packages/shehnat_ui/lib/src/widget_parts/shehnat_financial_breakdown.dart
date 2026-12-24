part of '../semantic_information.dart';

/// Financial presentation only. All signed amounts, totals, source and scope
/// are provided by the feature. Reuses the existing panel and token system.
class ShehnatFinancialBreakdown extends StatelessWidget {
  const ShehnatFinancialBreakdown({
    super.key,
    required this.title,
    required this.rows,
    this.metadata = const [],
  });
  final String title;
  final List<ShehnatDisplayValue> rows;
  final List<String> metadata;
  @override
  Widget build(BuildContext context) => ShehnatPanel(
    title: title,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final row in rows) _InformationRow(row),
        for (final line in metadata) ...[
          const SizedBox(height: ShehnatSpace.space1),
          Text(line, style: Theme.of(context).textTheme.bodySmall),
        ],
      ],
    ),
  );
}
