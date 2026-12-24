part of '../home_overview.dart';

/// Shown only while the investor has something to deal with.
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
      builder: (context, wallet) {
        final action = chooseHomeAction(
          access: context.watch<AccessBloc>().state,
          accountId: account.accountId,
        );
        // The hero card already asks for KYC.
        if (action == null ||
            (wallet is ReadFailed<WalletSnapshot> &&
                refusedForKyc(context, wallet.error))) {
          return const SizedBox.shrink();
        }
        final copy = InvestorStrings.of(context);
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
        };
        void open() {
          if (scope.isClosed || !auth.isCurrentSession(account)) {
            return;
          }
          if (destination != null) {
            context.go(destination);
            return;
          }
          context.read<AccessBloc>().add(const AccessRefreshRequested());
          scope.refreshDashboardReads();
        }

        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: InvestorCompactPanel(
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
              ],
            ),
          ),
        );
      },
    );
  }
}
