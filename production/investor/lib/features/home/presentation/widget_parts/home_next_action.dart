part of '../home_overview.dart';

class HomeNextAction extends StatelessWidget {
  const HomeNextAction({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = context.watch<FinancialScope>();
    final auth = context.watch<AuthBloc>();
    final session = auth.state;
    if (scope.isClosed ||
        session is! AuthAuthenticated ||
        !auth.isCurrentSession(session.account)) {
      return const SizedBox.shrink();
    }
    final account = session.account;
    return BlocBuilder<ReadBloc<WalletSnapshot>, ReadState<WalletSnapshot>>(
      bloc: scope.wallet,
      // The hero card already asks for KYC.
      builder: (context, wallet) =>
          wallet is ReadFailed<WalletSnapshot> &&
              refusedForKyc(context, wallet.error)
          ? const SizedBox.shrink()
          : BlocBuilder<ReadBloc<PortfolioData>, ReadState<PortfolioData>>(
              bloc: scope.portfolio,
              builder: (context, portfolio) =>
                  BlocBuilder<
                    ReadBloc<PostedReturnsSummary>,
                    ReadState<PostedReturnsSummary>
                  >(
                    bloc: scope.postedReturnsSummary,
                    builder: (context, returns) {
                      final access = context.watch<AccessBloc>().state;
                      final copy = InvestorStrings.of(context);
                      final demo = context.read<DemoControls?>();
                      final action = chooseHomeAction(
                        access: access,
                        accountId: account.accountId,
                        portfolio: portfolio is ReadReady<PortfolioData>
                            ? portfolio.value
                            : null,
                        returns: returns is ReadReady<PostedReturnsSummary>
                            ? returns.value
                            : null,
                        demo: demo != null,
                      );
                      final (
                        String title,
                        String description,
                        String? destination,
                      ) = switch (action) {
                        HomeAction.refresh => (
                          copy.homeRefreshAccess,
                          copy.companionUnavailable,
                          null,
                        ),
                        HomeAction.startVerification => (
                          copy.homeStartVerification,
                          copy.companionVerification,
                          '/kyc',
                        ),
                        HomeAction.resumeVerification => (
                          copy.homeResumeVerification,
                          copy.companionVerification,
                          '/kyc',
                        ),
                        HomeAction.corrections => (
                          copy.homeReviewCorrections,
                          copy.companionCorrection,
                          '/kyc',
                        ),
                        HomeAction.reviewStatus => (
                          copy.companionStatusAction,
                          copy.companionReview,
                          '/kyc/status',
                        ),
                        HomeAction.restricted => (
                          copy.companionStatusAction,
                          copy.companionRestricted,
                          '/kyc/status',
                        ),
                        HomeAction.explore => (
                          copy.homeExploreFirst,
                          copy.homeFirstInvestmentHint,
                          '/shipments',
                        ),
                        HomeAction.active => (
                          copy.homeFollowActive,
                          copy.homeOperationalScope,
                          '/portfolio?group=active',
                        ),
                        HomeAction.posted => (
                          copy.homeReviewPosted,
                          copy.homePostedScope,
                          '/portfolio?statement=posted',
                        ),
                        HomeAction.investments => (
                          copy.homeReadInvestments,
                          copy.portfolioScope,
                          '/portfolio',
                        ),
                        HomeAction.demo => (
                          copy.homeReadInvestments,
                          copy.portfolioScope,
                          '/portfolio',
                        ),
                      };
                      void open() {
                        if (scope.isClosed || !auth.isCurrentSession(account)) {
                          return;
                        }
                        if (destination != null) {
                          context.go(destination);
                          return;
                        }
                        context.read<AccessBloc>().add(
                          const AccessRefreshRequested(),
                        );
                        scope.refreshDashboardReads();
                      }

                      return InvestorCompactPanel(
                        title: copy.homeNextAction,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              description,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: ShehnatSpace.space1),
                            ShehnatButton(label: title, onPressed: open),
                            if (demo != null)
                              TextButton(
                                onPressed: demo.exit,
                                child: Text(copy.homeExitDemo),
                              ),
                            if (demo == null &&
                                access is AccessReady &&
                                access.account.id == account.accountId &&
                                access.canAccessEquity)
                              TextButton(
                                onPressed: () => context.go('/profile/equity'),
                                child: Text(copy.homeOwnership),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
            ),
    );
  }
}
