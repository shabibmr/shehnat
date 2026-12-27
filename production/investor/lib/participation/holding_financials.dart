import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/features/participation/domain/holding_actuals.dart';
import 'package:shehnat_investor/features/participation/domain/investment_projection.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_investor/widgets/kyc_required.dart';
import 'package:shehnat_investor/widgets/shared.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

import 'data.dart';
import 'holding_ledger_card.dart';
import 'journey_page.dart' show ShareholderTerms;

/// The trade's estimated figures beside its recorded ones.
class HoldingFinancials extends StatelessWidget {
  const HoldingFinancials({
    super.key,
    required this.listingId,
    required this.holding,
    required this.progress,
  });
  final String listingId;
  final Holding holding;
  final ListingProgress progress;

  @override
  Widget build(BuildContext context) {
    final scope = context.watch<FinancialScope>();
    final detailBloc = scope.listing(listingId);
    final fundingBloc = scope.fundingAllocation(listingId);
    final copy = InvestorStrings.of(context);
    final a = HoldingActuals(progress);
    String usd(BigInt? cents) =>
        cents == null ? '—' : usdFromCents(cents.toString());
    return BlocBuilder<ReadBloc<ListingDetail>, ReadState<ListingDetail>>(
      bloc: detailBloc,
      builder: (context, detailState) =>
          BlocBuilder<
            ReadBloc<CurrentFundingAllocation>,
            ReadState<CurrentFundingAllocation>
          >(
            bloc: fundingBloc,
            builder: (context, fundingState) {
              // Only the terms and funding of the trade as held.
              final detail =
                  detailState is ReadReady<ListingDetail> &&
                      (holding.versionId == null ||
                          detailState.value.approvedVersionId ==
                              holding.versionId)
                  ? detailState.value
                  : null;
              final funding =
                  fundingState is ReadReady<CurrentFundingAllocation> &&
                      fundingState.value.progress.targetCents ==
                          progress.expectedCostCents
                  ? fundingState.value
                  : null;
              final share = detail == null
                  ? null
                  : percentMillionths(detail.listing.investorProfitPct);
              final waived = funding?.depositWaived ?? false;
              final brokerCapital = funding == null
                  ? null
                  : BigInt.parse(
                      waived
                          ? funding.treasuryStandInCents!
                          : funding.progress.managerDepositCents,
                    );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: ShehnatSpace.space2,
                children: [
                  DetailKpiGrid(
                    tiles: [
                      DetailKpiTile(copy.dealAmountTitle, usd(a.target)),
                      DetailKpiTile(
                        copy.holdingExpensesIncurred,
                        usd(a.expenses),
                      ),
                      DetailKpiTile(
                        copy.financialsEstimatedSales,
                        usd(a.expectedSale),
                      ),
                      DetailKpiTile(copy.holdingActualSales, usd(a.received)),
                      DetailKpiTile(
                        copy.financialsEstimatedNetProfit,
                        usd(a.estimatedNet),
                      ),
                      DetailKpiTile(
                        copy.holdingActualNetProfit,
                        usd(a.actualNet),
                      ),
                    ],
                  ),
                  HoldingLedgerCard(
                    title: copy.financialsProfitBreakdown,
                    columns: [copy.holdingEstimate, copy.holdingActual],
                    rows: [
                      (
                        copy.financialsGrossProfit,
                        [usd(a.estimatedGross), usd(a.actualGross)],
                      ),
                      (
                        copy.calculatorServiceFeeShort,
                        [usd(a.estimatedFee), usd(a.actualFee)],
                      ),
                      (
                        copy.financialsNetProfit,
                        [usd(a.estimatedNet), usd(a.actualNet)],
                      ),
                    ],
                    children: [
                      if (!a.isFinal)
                        Text(
                          copy.holdingAwaitingSales,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                  if (share != null)
                    HoldingLedgerCard(
                      title: copy.financialsProfitSharing,
                      rows: [
                        (
                          copy.financialsInvestorShare,
                          [formatMillionthsPercent(share)],
                        ),
                        (
                          copy.financialsBrokerShare,
                          [
                            formatMillionthsPercent(
                              BigInt.from(1000000) - share,
                            ),
                          ],
                        ),
                      ],
                    ),
                  if (funding != null)
                    HoldingLedgerCard(
                      title: copy.financialsFundingAndSettlement,
                      rows: [
                        (
                          waived
                              ? InvestorStrings().infoTreasuryStandIn
                              : copy.financialsBrokersContribution,
                          [usd(brokerCapital)],
                        ),
                        (
                          copy.financialsInvestorsContribution,
                          [usd(a.target - brokerCapital!)],
                        ),
                        (
                          copy.financialsInvestmentReceived,
                          [
                            usd(
                              BigInt.parse(funding.progress.raisedCents) -
                                  BigInt.parse(
                                    funding.progress.managerDepositCents,
                                  ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  if (fundingState is ReadFailed<CurrentFundingAllocation> &&
                      !refusedForKyc(context, fundingState.error))
                    InvestorReadView(
                      bloc: fundingBloc,
                      builder: (_) => const SizedBox.shrink(),
                    ),
                  if (detail != null &&
                      detail.listing.shareholder.isShareholderListing)
                    ShareholderTerms(detail.listing.shareholder),
                ],
              );
            },
          ),
    );
  }
}
