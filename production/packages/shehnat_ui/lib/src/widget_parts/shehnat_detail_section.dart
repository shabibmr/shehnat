part of '../semantic_information.dart';

/// One group of readable facts. No individual cards or parsing.
class ShehnatDetailSection extends StatelessWidget {
  const ShehnatDetailSection({
    super.key,
    required this.title,
    required this.items,
  });
  final String title;
  final List<ShehnatDisplayValue> items;
  @override
  Widget build(BuildContext context) => ShehnatPanel(
    title: title,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const Divider(height: 1),
          _InformationRow(items[i]),
        ],
      ],
    ),
  );
}
