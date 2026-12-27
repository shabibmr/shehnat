import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/features/participation/domain/holding_actuals.dart';
import 'package:shehnat_investor/features/participation/domain/investment_projection.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_investor/widgets/kyc_required.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

import 'data.dart';
import 'holding_ledger_card.dart';

/// How this investor's payout follows from the recorded sales and expenses,
/// laid out as the opportunity calculator lays out its estimate. The posted
/// settlement, not this working, is what is paid.
class HoldingBreakup extends StatelessWidget {
  const HoldingBreakup({
    super.key,
    required this.listingId,
    required this.holding,
  });
  final String listingId;
  final Holding holding;

  @override
  Widget build(BuildContext context) {
    final scope = context.watch<FinancialScope>();
    final versionId = holding.versionId;
    final progressBloc = scope.progress(listingId, versionId: versionId);
    final detailBloc = scope.listing(listingId);
    final fundingBloc = scope.fundingAllocation(listingId);
    return BlocBuilder<ReadBloc<ListingProgress>, ReadState<ListingProgress>>(
      bloc: progressBloc,
      builder: (context, progress) =>
          BlocBuilder<ReadBloc<ListingDetail>, ReadState<ListingDetail>>(
            bloc: detailBloc,
            builder: (context, detail) =>
                BlocBuilder<
                  ReadBloc<CurrentFundingAllocation>,
                  ReadState<CurrentFundingAllocation>
                >(
                  bloc: fundingBloc,
                  builder: (context, funding) =>
                      BlocBuilder<
                        ReadBloc<PostedReturns>,
                        ReadState<PostedReturns>
                      >(
                        bloc: scope.postedReturns,
                        builder: (context, returns) {
                          // A KYC refusal is asked for elsewhere on the page.
                          if (progress is ReadFailed<ListingProgress> &&
                              refusedForKyc(context, progress.error)) {
                            return const SizedBox.shrink();
                          }
                          if (progress is ReadLoading<ListingProgress> ||
                              detail is ReadLoading<ListingDetail> ||
                              funding
                                  is ReadLoading<CurrentFundingAllocation>) {
                            return const InvestorLoading();
                          }
                          return _card(
                            context,
                            progress is ReadReady<ListingProgress>
                                ? progress.value
                                : null,
                            detail is ReadReady<ListingDetail>
                                ? detail.value
                                : null,
                            funding is ReadReady<CurrentFundingAllocation>
                                ? funding.value
                                : null,
                            returns is ReadReady<PostedReturns>
                                ? returns.value
                                : null,
                          );
                        },
                      ),
                ),
          ),
    );
  }

  Widget _card(
    BuildContext context,
    ListingProgress? progress,
    ListingDetail? detail,
    CurrentFundingAllocation? funding,
    PostedReturns? returns,
  ) {
    final copy = InvestorStrings.of(context);
    String usd(BigInt cents) => usdFromCents(cents.toString());
    Widget unavailable() => HoldingLedgerCard(
      title: copy.howItsWorkedOut,
      children: [Text(copy.holdingBreakupUnavailable)],
    );
    if (progress == null) return unavailable();
    final a = HoldingActuals(progress);
    if (!a.isFinal) {
      return HoldingLedgerCard(
        title: copy.howItsWorkedOut,
        rows: [
          (copy.holdingActualSales, [usd(a.received)]),
          (copy.holdingExpensesIncurred, [usd(a.expenses)]),
        ],
        children: [Text(copy.holdingAwaitingSales)],
      );
    }
    final mine = BigInt.parse(holding.netContributedCents);
    if (detail == null ||
        funding == null ||
        mine <= BigInt.zero ||
        (versionId != null && detail.approvedVersionId != versionId) ||
        funding.progress.targetCents != progress.expectedCostCents) {
      return unavailable();
    }
    final share = detail.listing.shareholder;
    final InvestmentProjection p;
    try {
      p = projectInvestment(
        ProjectionTerms(
          target: a.target,
          expectedSale: a.received,
          brokerCapital: BigInt.parse(funding.progress.managerDepositCents),
          treasuryCapital: BigInt.parse(funding.treasuryStandInCents ?? '0'),
          poolMillionths: percentMillionths(detail.listing.investorProfitPct),
          minimum: BigInt.one,
          maximum: a.target,
          shareholderBps: share.isShareholderListing
              ? share.shareholderShareBps
              : null,
        ),
        mine,
        cost: a.expenses,
      );
    } on FormatException {
      return unavailable();
    } on ExceptionalProjectedLoss {
      return unavailable();
    }
    final posted = returns?.items.where(
      (row) => row.listingId == holding.id && row.versionId == versionId,
    );
    final differs =
        posted != null &&
        posted.isNotEmpty &&
        !returns!.hasMore &&
        posted.fold(
              BigInt.zero,
              (sum, row) => sum + BigInt.parse(row.profitLossCents),
            ) !=
            p.yourResult;
    final treasury = p.terms.treasuryCapital > BigInt.zero;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: ShehnatSpace.space2,
      children: [
        if (differs)
          ShehnatCallout(
            message: copy.holdingBreakupDiffers,
            tone: ShehnatCalloutTone.attention,
          ),
        HoldingLedgerCard(
          title: copy.calculatorCapitalV2,
          rows: [
            if (p.terms.brokerCapital > BigInt.zero)
              (copy.calculatorBrokerCapital, [usd(p.terms.brokerCapital)]),
            if (treasury)
              (copy.calculatorTreasuryCapital, [usd(p.terms.treasuryCapital)]),
            (copy.calculatorOtherInvestors, [usd(p.otherCapital)]),
            (copy.calculatorYourCapital, [usd(p.investment)]),
          ],
        ),
        HoldingLedgerCard(
          title: copy.calculatorTradeV2,
          rows: [
            (copy.holdingActualSales, [usd(p.sale)]),
            (copy.holdingExpensesIncurred, [usd(-a.expenses)]),
            (copy.calculatorServiceFeeShort, [usd(-p.fee)]),
            (copy.calculatorNetDistributable, [usd(p.net)]),
          ],
        ),
        HoldingLedgerCard(
          title: copy.calculatorDistributionV2,
          rows: [
            (copy.calculatorBrokerTotalShare, [usd(p.brokerMargin)]),
            (copy.calculatorOtherInvestors, [usd(p.otherResult)]),
            if (treasury) ...[
              (copy.calculatorTreasuryMargin, [usd(p.treasuryResult)]),
              if (p.terms.shareholderBps != null) ...[
                (copy.calculatorShareholder, [usd(p.shareholder)]),
                (copy.calculatorReserve, [usd(p.reserve)]),
                (copy.calculatorTreasuryRetained, [usd(p.treasuryRetained)]),
              ],
            ],
            (copy.calculatorYourProfitLoss, [usd(p.yourResult)]),
            (copy.holdingYourPayout, [usd(p.payout)]),
          ],
        ),
      ],
    );
  }

  String? get versionId => holding.versionId;
}
