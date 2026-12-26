part of '../opportunity_card.dart';

class OpportunityJourney extends StatelessWidget {
  const OpportunityJourney({
    super.key,
    required this.origin,
    required this.destination,
    this.progress,
  });
  final String origin, destination;

  /// The Home form: funding progress takes the place of the route line.
  final Widget? progress;

  Widget _withProgress(BuildContext context, Widget progress) {
    final copy = InvestorStrings.of(context);
    final style = Theme.of(context).textTheme.titleMedium
        ?.copyWith(fontWeight: FontWeight.w700);
    Widget end(String place, TextAlign align) => Semantics(
      label: place,
      excludeSemantics: true,
      child: Text(copy.shortCountry(place), textAlign: align, style: style),
    );
    return LayoutBuilder(
      builder: (context, bounds) {
        // Side by side would break long place names inside a word when the
        // row is narrow for the reader's text size.
        if (bounds.maxWidth * 16 / MediaQuery.textScalerOf(context).scale(16) <
            250) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              end(origin, TextAlign.start),
              progress,
              end(destination, TextAlign.start),
            ],
          );
        }
        Widget side(String place, TextAlign align) => ConstrainedBox(
          constraints: BoxConstraints(maxWidth: bounds.maxWidth * .32),
          child: end(place, align),
        );
        return Row(
          spacing: ShehnatSpace.space1,
          children: [
            side(origin, TextAlign.start),
            Expanded(child: progress),
            side(destination, TextAlign.end),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (progress case final bar?) return _withProgress(context, bar);
    final copy = InvestorStrings.of(context);
    final t = ShehnatTokens.of(context);
    final text = Theme.of(context).textTheme;
    Widget end(String label, String place, TextAlign align) => Expanded(
      flex: 3,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ShehnatFitText(label, textAlign: align, style: text.labelSmall),
          ShehnatFitText(
            place,
            textAlign: align,
            style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
    return Semantics(
      label: '$origin → $destination',
      excludeSemantics: true,
      child: Row(
        children: [
          end(copy.cardFrom, origin, TextAlign.start),
          Expanded(
            flex: 2,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: ShehnatSpace.space1,
              ),
              child: Row(
                children: [
                  Expanded(child: Divider(color: t.signatureAccent)),
                  Icon(Icons.arrow_forward, size: 16, color: t.signatureAccent),
                ],
              ),
            ),
          ),
          end(copy.cardTo, destination, TextAlign.end),
        ],
      ),
    );
  }
}
