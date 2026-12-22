import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_investor/widgets/investor_funding_progress.dart';
import 'package:shehnat_investor/widgets/scene_art.dart';

const _medalSize = 92.0;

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
    final t = ShehnatTokens.of(context);
    final text = Theme.of(context).textTheme;
    final share = listing.investorProfitPct.replaceFirst(RegExp(r'\.0+$'), '');
    void open() => context.push('/shipments/${listing.id}');

    final details = Padding(
      padding: const EdgeInsets.all(ShehnatSpace.space2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            // Leaves room for the profit medallion.
            padding: const EdgeInsetsDirectional.only(end: _medalSize + 8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40),
              child: Semantics(
                header: true,
                child: ShehnatFitText(listing.name, style: text.titleLarge),
              ),
            ),
          ),
          if (categoryName case final name? when name.trim().isNotEmpty)
            Text(copy.productCategory(name), style: text.bodySmall),
          if (compact)
            ShehnatFitText(
              copy.homeListingTerms(
                usdFromCents(listing.minimumInvestmentCents),
                '${listing.cycleDays}',
              ),
              style: text.bodySmall,
            )
          else ...[
            if (origin != null && destination != null) ...[
              const SizedBox(height: ShehnatSpace.space2),
              _Journey(origin: origin!, destination: destination!),
            ],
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
          const SizedBox(height: ShehnatSpace.space2),
          InvestorReadView(
            quietForKyc: true,
            bloc: context.watch<FinancialScope>().fundingAllocation(listing.id),
            builder: (allocation) => ShehnatFundingProgress(
              basisPoints: fundingBasisPoints(
                allocation.progress.raisedCents,
                allocation.progress.targetCents,
              ),
              label: copy.fundingProgressRoundedDown,
              unavailableLabel: copy.fundingProgressUnavailable,
            ),
          ),
          if (!compact) ...[
            const SizedBox(height: ShehnatSpace.space2),
            _Figures(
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

    final card = LayoutBuilder(
      builder: (context, box) => Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SceneArt(name: '${categoryName ?? ''} ${listing.name}'),
              details,
            ],
          ),
          PositionedDirectional(
            end: ShehnatSpace.space2,
            // Straddles the lower edge of the artwork.
            top: box.maxWidth / SceneArt.aspectRatio - _medalSize / 2,
            child: _Medal(share: share, label: copy.cardProfitShare),
          ),
        ],
      ),
    );

    return Material(
      color: t.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ShehnatRadius.panel),
        side: BorderSide(color: t.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: compact
          ? InkWell(
              key: ValueKey('home-listing-${listing.id}'),
              onTap: open,
              child: card,
            )
          : card,
    );
  }
}

class _Medal extends StatelessWidget {
  const _Medal({required this.share, required this.label});
  final String share, label;

  @override
  Widget build(BuildContext context) {
    final t = ShehnatTokens.of(context);
    final text = Theme.of(context).textTheme;
    return Semantics(
      label: '$share% $label',
      excludeSemantics: true,
      child: Container(
        width: _medalSize,
        height: _medalSize,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: t.signatureBg,
          border: Border.all(color: t.signatureAccent, width: 2),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$share%',
                style: text.headlineMedium?.copyWith(
                  color: t.signatureAccent,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                label,
                style: text.labelSmall?.copyWith(color: t.signatureAccent),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Journey extends StatelessWidget {
  const _Journey({required this.origin, required this.destination});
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

class _Figures extends StatelessWidget {
  const _Figures({required this.items});
  final List<(String, String)> items;

  @override
  Widget build(BuildContext context) {
    final t = ShehnatTokens.of(context);
    final text = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.symmetric(horizontal: BorderSide(color: t.line)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            for (final (label, value) in items)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Semantics(
                    container: true,
                    child: Column(
                      children: [
                        ShehnatFitText(
                          label,
                          style: text.labelSmall,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 4),
                        ShehnatFitText(
                          value,
                          textAlign: TextAlign.center,
                          style: text.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
