part of '../investor_art_panel.dart';

/// Keep the exact, complete disclosures visible; group them as compact
/// separately readable items rather than compressing or hiding legal text.
class InvestorDisclosureList extends StatelessWidget {
  const InvestorDisclosureList({super.key, required this.items});
  final List<String> items;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final item in items)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.circle,
                    size: 7,
                    color: ShehnatTokens.of(context).primary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(item, style: Theme.of(context).textTheme.bodySmall),
              ),
            ],
          ),
        ),
    ],
  );
}
