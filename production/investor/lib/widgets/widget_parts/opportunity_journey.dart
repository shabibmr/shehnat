part of '../opportunity_card.dart';

class OpportunityJourney extends StatelessWidget {
  const OpportunityJourney({super.key, required this.origin, required this.destination});
  final String origin, destination;

  @override
  Widget build(BuildContext context) {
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
