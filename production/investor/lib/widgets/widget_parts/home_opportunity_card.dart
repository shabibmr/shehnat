part of '../opportunity_card.dart';

/// The Home form of an opportunity: what is traded, how far funding has got on
/// its route, and the profit expected for all investors together.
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
            style: text.titleMedium,
          ),
        ),
        ?quantities,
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
    String usd(String cents) =>
        usdFromCents(cents).replaceFirst(RegExp(r'\.00$'), '');
    final profit = expectedInvestorsProfit(listing);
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
              percentLabel: copy.fundedPercent,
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
            padding: const EdgeInsets.all(ShehnatSpace.space2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                if (largeText) ...[
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: art,
                  ),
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
                MergeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ShehnatFitText(
                        usd('$profit'),
                        style: text.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      Text(
                        profit.isNegative
                            ? copy.expectedInvestorsLoss
                            : copy.expectedInvestorsProfit,
                        style: text.bodySmall?.copyWith(color: t.inkMuted),
                      ),
                    ],
                  ),
                ),
                if (listing.shareholder.isShareholderListing)
                  Text(copy.shareholderListing2),
                if (listing.shareholder.depositWaived)
                  Text(copy.depositWaived2),
                Divider(height: 1, color: t.line),
                Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: 12,
                        children: [
                          Text(
                            copy.cycleDaysValue('${listing.cycleDays}'),
                            style: text.labelLarge,
                          ),
                          Text(
                            copy.dealAmountShort(usd(listing.dealAmountCents)),
                            style: text.labelLarge,
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right,
                      size: 20,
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
