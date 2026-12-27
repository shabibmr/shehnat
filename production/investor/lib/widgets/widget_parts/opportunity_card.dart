part of '../opportunity_card.dart';

/// An opportunity on Home and Explore. The whole card opens it.
class OpportunityCard extends StatelessWidget {
  const OpportunityCard(
    this.listing, {
    super.key,
    this.categoryName,
    this.origin,
    this.destination,
    this.quantities,
  });
  final ListingSummary listing;
  final String? categoryName, origin, destination;
  final Widget? quantities;

  @override
  Widget build(BuildContext context) => HomeOpportunityCard(
    listing,
    categoryName: categoryName,
    origin: origin,
    destination: destination,
    quantities: quantities,
    onTap: () => context.push('/opportunities/${listing.id}'),
  );
}
