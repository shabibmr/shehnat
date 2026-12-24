part of '../wallet_statement_view.dart';

class RecentWalletActivityView extends StatelessWidget {
  const RecentWalletActivityView({
    super.key,
    required this.bloc,
    required this.onViewStatement,
    this.quietForKyc = false,
  });

  /// Another part of the screen already asks for KYC.
  final bool quietForKyc;

  final WalletStatementBloc bloc;
  final VoidCallback onViewStatement;

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<WalletStatementBloc, WalletStatementState>(
        bloc: bloc,
        builder: (context, state) =>
            quietForKyc && refusedForKyc(context, state.error)
            ? const SizedBox.shrink()
            : InvestorArtPanel(
                title: InvestorStrings.of(context).recentWalletActivity,
                illustration: ShehnatArt.wallet,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (state.loading)
                      const InvestorLoading(showLabel: false)
                    else if (refusedForKyc(context, state.error))
                      const KycRequired()
                    else if (state.error case final error?) ...[
                      InvestorNotice(
                        lead: InvestorStrings.of(context)
                            .unableToLoadWalletActivity,
                        message: participationError(error),
                      ),
                      ShehnatButton(
                        label: InvestorStrings.of(context).retryWalletActivity,
                        onPressed: () =>
                            bloc.add(const WalletStatementRefreshRequested()),
                      ),
                    ] else if (state.items.isEmpty)
                      ShehnatEmptyState(
                        illustration: ShehnatArt.wallet,
                        title: InvestorStrings.of(context)
                            .noRecordedWalletActivity,
                      )
                    else
                      for (final item in state.items)
                        _PostedWalletRow(item: item),
                    ShehnatButton(
                      label: InvestorStrings.of(context).viewWalletStatement,
                      variant: ShehnatButtonVariant.secondary,
                      onPressed: onViewStatement,
                    ),
                  ],
                ),
              ),
      );
}
