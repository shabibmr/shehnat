import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// Investor-only presentation. The transparent artwork crosses the top
/// surface edge, within space owned by this widget; it cannot obscure the
/// header, body, adjacent cards or touch targets.
class InvestorArtPanel extends StatelessWidget {
  const InvestorArtPanel({
    super.key,
    this.title,
    this.header,
    this.illustration,
    this.artwork,
    required this.child,
  }) : assert(title != null || header != null),
       assert(illustration != null || artwork != null);

  final String? title;
  final Widget? header, artwork;
  final ShehnatArt? illustration;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = ShehnatTokens.of(context);
    final text = Theme.of(context).textTheme;
    final heading =
        header ??
        Semantics(
          header: true,
          child: ShehnatFitText(title!, style: text.titleMedium),
        );
    return LayoutBuilder(
      builder: (context, box) {
        final stackHeader =
            box.maxWidth < 280 ||
            MediaQuery.textScalerOf(context).scale(16) > 22;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: tokens.surface,
                border: Border.all(color: tokens.line),
                borderRadius: BorderRadius.circular(ShehnatRadius.panel),
              ),
              child: DefaultTextStyle(
                style: text.bodyMedium!.copyWith(color: tokens.ink),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (stackHeader) ...[
                      const SizedBox(height: 54),
                      heading,
                    ] else
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(child: heading),
                          const SizedBox(width: 92, height: 54),
                        ],
                      ),
                    const SizedBox(height: 8),
                    child,
                  ],
                ),
              ),
            ),
            PositionedDirectional(
              top: 0,
              end: 12,
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: SizedBox.square(
                    dimension: 84,
                    child:
                        artwork ?? ShehnatIllustration(illustration!, size: 84),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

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

/// Compact record/form surface, kept local to Investor. No fixed row heights,
/// no elision of exact amounts, dates or identifiers, and no hidden actions.
class InvestorCompactPanel extends StatelessWidget {
  const InvestorCompactPanel({super.key, this.title, required this.child});
  final String? title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = ShehnatTokens.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.surface,
        border: Border.all(color: tokens.line),
        borderRadius: BorderRadius.circular(ShehnatRadius.panel),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: DefaultTextStyle(
          style: text.bodyMedium!.copyWith(color: tokens.ink),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (title != null) ...[
                Semantics(
                  header: true,
                  child: ShehnatFitText(title!, style: text.titleMedium),
                ),
                const SizedBox(height: 8),
              ],
              child,
            ],
          ),
        ),
      ),
    );
  }
}
