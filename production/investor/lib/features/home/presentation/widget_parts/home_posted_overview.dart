part of '../home_overview.dart';

/// Keep independently validated summary amounts when history is unavailable.
/// Once history is ready, reuse the existing authoritative agreement widget.
class HomePostedOverview extends StatelessWidget {
  const HomePostedOverview({
    super.key,
    this.hideAmounts = false,
    this.shownInWallet = false,
  });
  final bool hideAmounts;

  /// The wallet card already shows the settled result, so only the link is
  /// needed here, unless the records disagree and the investor must be warned.
  final bool shownInWallet;

  @override
  Widget build(BuildContext context) {
    final link = TextButton(
      onPressed: () => context.go('/portfolio?statement=posted'),
      child: Text(InvestorStrings.of(context).viewPostedSettlements),
    );
    if (hideAmounts) return link;
    if (!shownInWallet) return _summary(context);
    final scope = context.watch<FinancialScope>();
    return BlocBuilder<
      ReadBloc<PostedReturnsSummary>,
      ReadState<PostedReturnsSummary>
    >(
      bloc: scope.postedReturnsSummary,
      builder: (context, summary) =>
          BlocBuilder<ReadBloc<PostedReturns>, ReadState<PostedReturns>>(
            bloc: scope.postedReturns,
            builder: (context, returns) =>
                summary is ReadReady<PostedReturnsSummary> &&
                    returns is ReadReady<PostedReturns> &&
                    postedStatementAgreement(summary.value, returns.value) ==
                        PostedStatementAgreement.conflict
                ? _summary(context)
                : BlocBuilder<
                    ReadBloc<WalletSnapshot>,
                    ReadState<WalletSnapshot>
                  >(
                    bloc: scope.wallet,
                    builder: (context, wallet) =>
                        wallet is ReadReady<WalletSnapshot>
                        ? const SizedBox.shrink()
                        : link,
                  ),
          ),
    );
  }

  Widget _summary(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final scope = context.watch<FinancialScope>();
    return InvestorReadView<PostedReturnsSummary>(
      bloc: scope.postedReturnsSummary,
      quietForKyc: true,
      builder: (summary) =>
          BlocBuilder<ReadBloc<PostedReturns>, ReadState<PostedReturns>>(
            bloc: scope.postedReturns,
            builder: (context, state) {
              if (state is ReadReady<PostedReturns>) {
                return InvestorReadView<PostedReturns>(
                  bloc: scope.postedReturns,
                  hasMore: (returns) => returns.hasMore,
                  builder: (returns) => PostedSettlementView(
                    summary: summary,
                    returns: returns,
                    onOpen: () => context.go('/portfolio?statement=posted'),
                  ),
                );
              }
              return ShehnatPanel(
                title: copy.postedStatementTitle,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (summary.allocationCount == '0')
                      Text(copy.noPostedSettlements)
                    else ...[
                      ShehnatMetricGroup(
                        minimumCellWidth: 136,
                        maxColumns: 1,
                        items: [
                          ShehnatDisplayValue(
                            copy.infoRecordedPayout,
                            usdFromCents(summary.payoutCents),
                            numeric: true,
                            total: true,
                          ),
                        ],
                      ),
                      ShehnatMetricGroup(
                        minimumCellWidth: 136,
                        items: [
                          ShehnatDisplayValue(
                            copy.infoPostedCapital,
                            usdFromCents(summary.capitalCents),
                            numeric: true,
                          ),
                          ShehnatDisplayValue(
                            copy.infoPostedProfitLoss,
                            usdFromCents(summary.profitLossCents),
                            numeric: true,
                          ),
                          ShehnatDisplayValue(
                            copy.infoPostedAllocations,
                            summary.allocationCount,
                            numeric: true,
                          ),
                        ],
                      ),
                    ],
                    InvestorReadView<PostedReturns>(
                      bloc: scope.postedReturns,
                      builder: (_) => const SizedBox.shrink(),
                    ),
                    ShehnatButton(
                      label: copy.viewPostedSettlements,
                      variant: ShehnatButtonVariant.secondary,
                      onPressed: () =>
                          context.go('/portfolio?statement=posted'),
                    ),
                  ],
                ),
              );
            },
          ),
    );
  }
}
