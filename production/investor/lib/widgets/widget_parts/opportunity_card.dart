part of '../opportunity_card.dart';

/// An illustrated opportunity. [compact] is the Home form, where the whole
/// card opens the opportunity.
class OpportunityCard extends StatelessWidget {
  const OpportunityCard(
    this.listing, {
    super.key,
    this.categoryName,
    this.origin,
    this.destination,
    this.compact = false,
    this.quantities,
  });
  final ListingSummary listing;
  final String? categoryName, origin, destination;
  final bool compact;
  final Widget? quantities;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final text = Theme.of(context).textTheme;
    final share = listing.investorProfitPct.replaceFirst(RegExp(r'\.0+$'), '');
    void open() => context.push('/shipments/${listing.id}');
    if (compact) {
      return HomeOpportunityCard(
        listing,
        categoryName: categoryName,
        origin: origin,
        destination: destination,
        quantities: quantities,
        onTap: open,
      );
    }

    final details = Padding(
      padding: const EdgeInsets.all(ShehnatSpace.space2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(listing.name, style: text.titleLarge),
          ),
          const SizedBox(height: ShehnatSpace.space1),
          Text(
            '${copy.overviewProfitShare}: $share%',
            style: text.bodySmall,
          ),
          if (origin != null && destination != null) ...[
            const SizedBox(height: ShehnatSpace.space1),
            OpportunityJourney(origin: origin!, destination: destination!),
          ] else
            Text(copy.opportunityRouteUnavailable, style: text.bodySmall),
          const SizedBox(height: ShehnatSpace.space1),
          Text(
            '${copy.overviewCycle} · '
            '${copy.cycleDaysValue('${listing.cycleDays}')}',
            style: text.bodySmall,
          ),
          if (listing.daysToStart(DateTime.now()) case final days?)
            Text(
              copy.tradeStartEta(days),
              semanticsLabel: copy.tradeStartsIn(days),
              style: text.bodySmall,
            ),
          if (listing.shareholder.isShareholderListing)
            Text(copy.shareholderListing2),
          if (listing.shareholder.depositWaived) Text(copy.depositWaived2),
          Text(
            copy.dealAmountUsd(usdAmountFromCents(listing.dealAmountCents)),
            style: text.bodySmall,
          ),
          ?quantities,
          const SizedBox(height: ShehnatSpace.space2),
          InvestorReadView(
            quietForKyc: true,
            bloc: context.watch<FinancialScope>().fundingAllocation(listing.id),
            builder: (allocation) {
              final progress = allocation.progress;
              final status = fundingStatusLabel(
                copy,
                progress.status,
                progress.remainingCents,
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: ShehnatSpace.space1,
                children: [
                  Text(status, style: text.labelLarge),
                  ShehnatFundingProgress(
                    basisPoints: fundingBasisPoints(
                      progress.raisedCents,
                      progress.targetCents,
                    ),
                    label: copy.fundingProgressRoundedDown,
                    unavailableLabel: copy.fundingProgressUnavailable,
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: ShehnatSpace.space2),
          OpportunityFigures(
            items: [
              (copy.cardTarget, usdFromCents(listing.fundingTargetCents)),
              (copy.cardMinimum, usdFromCents(listing.minimumInvestmentCents)),
              (
                copy.cardMargin,
                usdFromCents(
                  (BigInt.parse(listing.expectedSaleCents) -
                          BigInt.parse(listing.fundingTargetCents))
                      .toString(),
                ),
              ),
            ],
          ),
          const SizedBox(height: ShehnatSpace.space2),
          ShehnatButton(
            label: copy.viewOpportunity,
            onPressed: open,
            variant: ShehnatButtonVariant.secondary,
          ),
        ],
      ),
    );

    return OpportunityCardSurface(
      artwork: InvestorHeroArt(
        tradeIllustration(listing.name, categoryName),
        key: ValueKey('opportunity-card-art-${listing.id}'),
        size: 144,
      ),
      details: details,
    );
  }
}
