part of '../opportunity_card.dart';

/// An illustrated opportunity. [compact] is the Home carousel form, where the
/// whole card opens the opportunity.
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
          if (categoryName case final name? when name.trim().isNotEmpty)
            Text(copy.productCategory(name), style: text.bodySmall),
          if (origin != null && destination != null) ...[
            const SizedBox(height: ShehnatSpace.space1),
            OpportunityJourney(origin: origin!, destination: destination!),
          ] else
            Text(copy.opportunityRouteUnavailable, style: text.bodySmall),
          if (compact)
            ShehnatFitText(
              copy.homeListingTerms(
                usdFromCents(listing.minimumInvestmentCents),
                '${listing.cycleDays}',
              ),
              style: text.bodySmall,
            )
          else ...[
            const SizedBox(height: ShehnatSpace.space1),
            Text(
              copy.plannedCycleDaysAfterFull('${listing.cycleDays}'),
              style: text.bodySmall,
            ),
          ],
          if (listing.shareholder.isShareholderListing)
            Text(copy.shareholderListing2),
          if (listing.shareholder.depositWaived) Text(copy.depositWaived2),
          Text(
            copy.dealAmountUsd(usdAmountFromCents(listing.dealAmountCents)),
            style: text.bodySmall,
          ),
          ?quantities,
          Text(copy.opportunityCapitalAtRisk, style: text.bodySmall),
          const SizedBox(height: ShehnatSpace.space2),
          InvestorReadView(
            quietForKyc: true,
            bloc: context.watch<FinancialScope>().fundingAllocation(listing.id),
            builder: (allocation) {
              final progress = allocation.progress;
              final status = switch (progress.status) {
                'live' when BigInt.parse(progress.remainingCents) > BigInt.zero =>
                  copy.fundingOpen,
                'live' => copy.fundingFull,
                'expired' => copy.fundingExpired,
                'cancelled' => copy.fundingCancelled,
                'sold' => copy.fundingSold,
                'completed' || 'funded' => copy.fundingClosed,
                _ => copy.fundingUnavailable,
              };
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
          if (!compact) ...[
            const SizedBox(height: ShehnatSpace.space2),
            OpportunityFigures(
              items: [
                (copy.cardTarget, usdFromCents(listing.fundingTargetCents)),
                (
                  copy.cardMinimum,
                  usdFromCents(listing.minimumInvestmentCents),
                ),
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
        ],
      ),
    );

    return OpportunityCardSurface(
      artwork: InvestorHeroArt(
        tradeIllustration('${categoryName ?? ''} ${listing.name}'),
        key: ValueKey('opportunity-card-art-${listing.id}'),
        size: compact ? 112 : 144,
      ),
      details: details,
      onTap: compact ? open : null,
      tapKey: compact ? ValueKey('home-listing-${listing.id}') : null,
    );
  }
}
