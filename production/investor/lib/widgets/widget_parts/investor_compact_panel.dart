part of '../investor_art_panel.dart';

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
