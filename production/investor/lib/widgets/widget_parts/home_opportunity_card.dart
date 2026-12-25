part of '../opportunity_card.dart';

/// The Home form of an opportunity: route, three key figures and funding first,
/// with every trade term still on the card.
class HomeOpportunityCard extends StatelessWidget {
  const HomeOpportunityCard(
    this.listing, {
    super.key,
    required this.onTap,
    this.categoryName,
    this.origin,
    this.destination,
    this.quantities,
  });
  final ListingSummary listing;
  final VoidCallback onTap;
  final String? categoryName, origin, destination;
  final Widget? quantities;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final t = ShehnatTokens.of(context);
    final text = Theme.of(context).textTheme;
    final largeText = MediaQuery.textScalerOf(context).scale(16) > 22;
    final share = listing.investorProfitPct.replaceFirst(RegExp(r'\.0+$'), '');
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(listing.name, style: text.titleMedium),
        ),
        if (categoryName case final name? when name.trim().isNotEmpty)
          Text(name, style: text.bodySmall),
      ],
    );
    final art = DecoratedBox(
      decoration: BoxDecoration(
        color: t.surfaceSubtle,
        borderRadius: BorderRadius.circular(ShehnatRadius.control),
      ),
      child: Padding(
        padding: const EdgeInsets.all(ShehnatSpace.space1 / 2),
        child: InvestorHeroArt(
          tradeIllustration('${categoryName ?? ''} ${listing.name}'),
          key: ValueKey('opportunity-card-art-${listing.id}'),
          size: 80,
        ),
      ),
    );
    final figures = [
      ('$share%', copy.overviewProfitShare),
      (
        usdFromCents(listing.minimumInvestmentCents),
        copy.minimumContributionLabel,
      ),
      (
        copy.cycleDaysValue('${listing.cycleDays}'),
        copy.plannedAfterFullFunding,
      ),
    ];
    Widget figure((String, String) item) => Semantics(
      container: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ShehnatFitText(
            item.$1,
            style: text.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(item.$2, style: text.bodySmall?.copyWith(color: t.inkMuted)),
        ],
      ),
    );
    final rule = Divider(height: 1, color: t.line);
    final dealAmount = 'USD ${usdAmountFromCents(listing.dealAmountCents)}';
    final strong = text.bodySmall?.copyWith(fontWeight: FontWeight.w700);

    return Material(
      color: t.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ShehnatRadius.card),
        side: BorderSide(color: t.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('home-listing-${listing.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(ShehnatSpace.space2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              if (largeText) ...[
                Align(alignment: AlignmentDirectional.centerStart, child: art),
                title,
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 12,
                  children: [
                    Expanded(child: title),
                    art,
                  ],
                ),
              if (origin != null && destination != null)
                OpportunityJourney(
                  origin: origin!,
                  destination: destination!,
                  sailing: true,
                )
              else
                Text(copy.opportunityRouteUnavailable, style: text.bodySmall),
              rule,
              if (largeText)
                for (final item in figures) figure(item)
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: ShehnatSpace.space1,
                  children: [
                    for (final item in figures) Expanded(child: figure(item)),
                  ],
                ),
              rule,
              InvestorReadView(
                quietForKyc: true,
                bloc: context.watch<FinancialScope>().fundingAllocation(
                  listing.id,
                ),
                builder: (allocation) {
                  final progress = allocation.progress;
                  return ShehnatFundingProgress(
                    basisPoints: fundingBasisPoints(
                      progress.raisedCents,
                      progress.targetCents,
                    ),
                    title: fundingStatusLabel(
                      copy,
                      progress.status,
                      progress.remainingCents,
                    ),
                    percentLabel: copy.fundedPercent,
                    label: copy.fundingProgressRoundedDown,
                    unavailableLabel: copy.fundingProgressUnavailable,
                  );
                },
              ),
              if (listing.shareholder.isShareholderListing)
                Text(copy.shareholderListing2),
              if (listing.shareholder.depositWaived) Text(copy.depositWaived2),
              if (largeText) ...[
                Text(copy.dealAmountLabel, style: text.bodySmall),
                Text(dealAmount, style: strong),
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 12,
                  children: [
                    Expanded(
                      child: Text(copy.dealAmountLabel, style: text.bodySmall),
                    ),
                    Text(dealAmount, style: strong),
                  ],
                ),
              ?quantities,
              rule,
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: ShehnatSpace.space1,
                children: [
                  Text(
                    copy.opportunityCapitalAtRisk,
                    style: text.labelLarge?.copyWith(color: t.statusAttention),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          copy.viewOpportunity,
                          style: text.labelLarge?.copyWith(color: t.primary),
                        ),
                      ),
                      Icon(Icons.chevron_right, size: 20, color: t.primary),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
