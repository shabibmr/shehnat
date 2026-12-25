part of '../opportunity_card.dart';

class OpportunityJourney extends StatelessWidget {
  const OpportunityJourney({
    super.key,
    required this.origin,
    required this.destination,
    this.sailing = false,
  });
  final String origin, destination;

  /// The Home form: a ship on the route, with full place names beneath it.
  final bool sailing;

  Widget _sailing(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final t = ShehnatTokens.of(context);
    final text = Theme.of(context).textTheme;
    Widget end(String label, String place, TextAlign align) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, textAlign: align, style: text.labelSmall),
        Text(
          place,
          textAlign: align,
          style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
    // Two columns would break long place names inside a word at large text.
    final stacked = MediaQuery.textScalerOf(context).scale(16) > 22;
    final wake = Expanded(child: Divider(color: t.signatureAccent));
    return Semantics(
      label: '$origin → $destination',
      excludeSemantics: true,
      child: Column(
        children: [
          // The ship sails towards the destination in either text direction.
          Row(
            children: [
              wake,
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: ShehnatSpace.space1,
                ),
                child: Transform.flip(
                  flipX: Directionality.of(context) == TextDirection.rtl,
                  child: const InvestorHeroArt(
                    InvestorIllustration.ship,
                    size: 36,
                  ),
                ),
              ),
              wake,
            ],
          ),
          if (stacked) ...[
            end(copy.cardFrom, origin, TextAlign.start),
            end(copy.cardTo, destination, TextAlign.start),
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: ShehnatSpace.space2,
              children: [
                Expanded(child: end(copy.cardFrom, origin, TextAlign.start)),
                Expanded(child: end(copy.cardTo, destination, TextAlign.end)),
              ],
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (sailing) return _sailing(context);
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
