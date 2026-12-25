part of '../opportunity_card.dart';

/// The Home form of an opportunity: what is traded, how far funding has got on
/// its route, and the part of the profit that goes to investors.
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
    // Home cards read two points larger than the rest of the app.
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        textTheme: theme.textTheme.apply(fontSizeDelta: 2),
      ),
      child: Builder(builder: _card),
    );
  }

  Widget _card(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final t = ShehnatTokens.of(context);
    final text = Theme.of(context).textTheme;
    final largeText = MediaQuery.textScalerOf(context).scale(16) > 22;
    // The route already names the destination.
    final suffix = ' to $destination';
    final name = listing.name.endsWith(suffix)
        ? listing.name.substring(0, listing.name.length - suffix.length)
        : listing.name;
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            name,
            semanticsLabel: [name, ?categoryName].join(', '),
            style: text.titleMedium?.copyWith(fontSize: 20, height: 1.4),
          ),
        ),
        ?quantities,
      ],
    );
    final art = InvestorHeroArt(
      tradeIllustration(listing.name, categoryName),
      key: ValueKey('opportunity-card-art-${listing.id}'),
      size: 144,
    );
    final share = shownQuantity(listing.investorProfitPct);
    final terms = Column(
      crossAxisAlignment: largeText
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.end,
      children: [
        Semantics(
          label: '$share% ${copy.overviewProfitShare}',
          excludeSemantics: true,
          child: ShehnatFitText(
            '$share%',
            style: text.headlineMedium?.copyWith(
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        Text(
          copy.cycleDaysValue('${listing.cycleDays}'),
          style: text.labelLarge,
        ),
      ],
    );
    String usd(String cents) =>
        usdFromCents(cents).replaceFirst(RegExp(r'\.00$'), '');
    final funding = context.watch<FinancialScope>().fundingAllocation(
      listing.id,
    );
    final progress =
        BlocBuilder<
          ReadBloc<CurrentFundingAllocation>,
          ReadState<CurrentFundingAllocation>
        >(
          bloc: funding,
          builder: (context, state) {
            final points = switch (state) {
              ReadReady(:final value) => fundingBasisPoints(
                value.progress.raisedCents,
                value.progress.targetCents,
              ),
              _ => null,
            };
            // The read view below explains why there is no percentage.
            if (points == null) return Divider(height: 20, color: t.line);
            return ShehnatFundingProgress(
              basisPoints: points,
              marker: const SailingShip(),
              label: copy.fundingProgressRoundedDown,
              unavailableLabel: copy.fundingProgressUnavailable,
            );
          },
        );

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(ShehnatRadius.card),
        boxShadow: [
          BoxShadow(
            color: t.ink.withValues(alpha: .1),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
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
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                Center(child: art),
                if (largeText) ...[
                  title,
                  terms,
                ] else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: ShehnatSpace.space1,
                    children: [
                      Expanded(flex: 2, child: title),
                      Expanded(child: terms),
                    ],
                  ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (origin != null && destination != null)
                      OpportunityJourney(
                        origin: origin!,
                        destination: destination!,
                        progress: progress,
                      )
                    else ...[
                      Text(
                        copy.opportunityRouteUnavailable,
                        style: text.bodySmall,
                      ),
                      progress,
                    ],
                    InvestorReadView(
                      quietForKyc: true,
                      bloc: funding,
                      builder: (allocation) {
                        final progress = allocation.progress;
                        final status = fundingStatusLabel(
                          copy,
                          progress.status,
                          progress.remainingCents,
                        );
                        if (fundingBasisPoints(
                              progress.raisedCents,
                              progress.targetCents,
                            ) ==
                            null) {
                          return Text(
                            copy.fundingProgressUnavailable,
                            style: text.bodySmall,
                          );
                        }
                        // Open is what the percentage already says.
                        if (status == copy.fundingOpen) {
                          return const SizedBox.shrink();
                        }
                        return Text(
                          status,
                          textAlign: TextAlign.center,
                          style: text.bodySmall,
                        );
                      },
                    ),
                  ],
                ),
                if (listing.shareholder.isShareholderListing)
                  Text(copy.shareholderListing2),
                if (listing.shareholder.depositWaived)
                  Text(copy.depositWaived2),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  spacing: 12,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: ShehnatSpace.space1 / 2,
                        children: [
                          BlocBuilder<
                            ReadBloc<CurrentFundingAllocation>,
                            ReadState<CurrentFundingAllocation>
                          >(
                            bloc: funding,
                            builder: (context, state) => Text(switch (state) {
                              ReadReady(:final value) => copy.fundedOfDeal(
                                usd(value.progress.raisedCents),
                                usd(listing.dealAmountCents),
                              ),
                              // The deal amount is never hidden.
                              _ => copy.dealAmountShort(
                                usd(listing.dealAmountCents),
                              ),
                            }, style: text.labelLarge),
                          ),
                          if (listing.daysToStart(DateTime.now())
                              case final days?)
                            Text(
                              copy.tradeStartEta(days),
                              semanticsLabel: copy.tradeStartsIn(days),
                              style: text.labelLarge,
                            ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right,
                      size: 28,
                      color: t.primary,
                      semanticLabel: copy.viewOpportunity,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
