part of '../opportunity_card.dart';

/// The card of an opportunity: what is traded, how far funding has got on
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
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) => _card(context, bounds.maxWidth),
  );

  Widget _card(BuildContext context, double cardWidth) {
    final copy = InvestorStrings.of(context);
    final t = ShehnatTokens.of(context);
    final text = Theme.of(context).textTheme;
    // Stack when the card is too narrow for the reader's text size.
    final largeText =
        cardWidth * 16 / MediaQuery.textScalerOf(context).scale(16) < 250;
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
            style: text.titleLarge?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        ?quantities,
      ],
    );
    final art = DecoratedBox(
      decoration: BoxDecoration(
        color: t.primary.withValues(alpha: .1),
        shape: BoxShape.circle,
      ),
      child: Padding(
        padding: EdgeInsets.all(largeText ? 6 : 8),
        child: InvestorHeroArt(
          tradeIllustration(listing.name, categoryName),
          key: ValueKey('opportunity-card-art-${listing.id}'),
          size: largeText ? 56 : 72,
        ),
      ),
    );
    final share = shownQuantity(listing.investorProfitPct);
    final terms = Column(
      crossAxisAlignment: largeText
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.end,
      spacing: 4,
      children: [
        Semantics(
          label: '$share% ${copy.overviewProfitShare}',
          excludeSemantics: true,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: t.primary,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: ShehnatFitText(
                '$share%',
                style: text.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: t.onPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ),
        Text(
          copy.cycleDaysValue('${listing.cycleDays}'),
          style: text.bodyMedium?.copyWith(
            color: t.inkMuted,
            fontWeight: FontWeight.w500,
          ),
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
            return ShehnatShipProgressIndicator(
              basisPoints: points,
              showLabel: false,
              marker: const InvestorHeroArt(
                InvestorIllustration.funding,
                size: 40,
              ),
              label: copy.fundingProgressRoundedDown,
              unavailableLabel: copy.fundingProgressUnavailable,
            );
          },
        );
    final daysToStart = listing.daysToStart(DateTime.now());

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(ShehnatRadius.card),
        boxShadow: [
          BoxShadow(
            color: t.ink.withValues(alpha: .06),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: t.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ShehnatRadius.card),
          side: GoldBorders.side,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('home-listing-${listing.id}'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                if (largeText) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    spacing: ShehnatSpace.space2,
                    children: [
                      art,
                      Expanded(child: title),
                    ],
                  ),
                  terms,
                ] else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    spacing: ShehnatSpace.space2,
                    children: [
                      art,
                      Expanded(flex: 2, child: title),
                      terms,
                    ],
                  ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 6,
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
                        style: text.bodyLarge,
                      ),
                      progress,
                    ],
                    BlocBuilder<
                      ReadBloc<CurrentFundingAllocation>,
                      ReadState<CurrentFundingAllocation>
                    >(
                      bloc: funding,
                      builder: (context, state) {
                        final textValue = switch (state) {
                          ReadReady(:final value) => () {
                            final base = copy.fundedOfDeal(
                              usd(value.progress.raisedCents),
                              usd(listing.dealAmountCents),
                            );
                            final points = fundingBasisPoints(
                              value.progress.raisedCents,
                              value.progress.targetCents,
                            );
                            if (points == null) return base;
                            final pct = points % 100 == 0
                                ? '${points ~/ 100}%'
                                : '${points ~/ 100}.${(points % 100).toString().padLeft(2, '0')}%';
                            return '$base ($pct)';
                          }(),
                          // The deal amount is never hidden.
                          _ => copy.dealAmountShort(
                            usd(listing.dealAmountCents),
                          ),
                        };
                        return Text(
                          textValue,
                          textAlign: TextAlign.center,
                          style: text.bodyMedium?.copyWith(
                            color: t.inkMuted,
                            fontWeight: FontWeight.w500,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        );
                      },
                    ),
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
                            style: text.bodyLarge,
                          );
                        }
                        // Open is what the percentage already says.
                        if (status == copy.fundingOpen) {
                          return const SizedBox.shrink();
                        }
                        return Text(
                          status,
                          textAlign: TextAlign.center,
                          style: text.bodyLarge,
                        );
                      },
                    ),
                  ],
                ),
                if (listing.shareholder.isShareholderListing)
                  Text(copy.shareholderListing2, style: text.bodyLarge),
                if (listing.shareholder.depositWaived)
                  Text(copy.depositWaived2, style: text.bodyLarge),
                Divider(height: 1, color: t.line),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  spacing: 12,
                  children: [
                    // Flexible, so a long label wraps instead of overflowing.
                    Expanded(
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: daysToStart == null
                            ? null
                            :
                            DecoratedBox(
                              decoration: BoxDecoration(
                                color: t.primary.withValues(alpha: .08),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                child: Text(
                                  copy.tradeStartEta(daysToStart),
                                  semanticsLabel: copy.tradeStartsIn(daysToStart),
                                  style: text.labelMedium?.copyWith(
                                    color: t.primary,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right,
                      size: 24,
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
