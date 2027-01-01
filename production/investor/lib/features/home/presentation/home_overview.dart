import 'package:shehnat_investor/features/notifications/service/notification_coordinator.dart';
import 'package:shehnat_investor/widgets/investor_art_panel.dart';
import 'package:shehnat_investor/widgets/investor_hero_art.dart';
import 'package:shehnat_investor/widgets/investor_decorative_motion.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_event.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_state.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/features/portfolio/presentation/payout_figures.dart';
import 'package:shehnat_investor/features/portfolio/presentation/posted_statement.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/widgets/investor_companion.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_investor/widgets/kyc_required.dart';

// Shareable widgets each live in a separately named part file.
part 'widget_parts/home_greeting.dart';
part 'widget_parts/home_next_action.dart';
part 'widget_parts/home_wallet_overview.dart';
part 'widget_parts/home_notification_bell.dart';
part 'widget_parts/home_posted_overview.dart';

enum HomeAction {
  refresh,
  startVerification,
  resumeVerification,
  reviewStatus,
  corrections,
  restricted,
}

/// What the investor must deal with, or null when nothing needs doing.
/// Deterministic presentation, not a permission or investment recommendation.
HomeAction? chooseHomeAction({
  required AccessState access,
  required String? accountId,
}) => switch (CompanionPresentation.fromAccess(access, accountId).status) {
  CompanionStatus.checking || CompanionStatus.ready => null,
  CompanionStatus.unavailable => HomeAction.refresh,
  CompanionStatus.review => HomeAction.reviewStatus,
  CompanionStatus.correction => HomeAction.corrections,
  CompanionStatus.restricted => HomeAction.restricted,
  CompanionStatus.verification =>
    access is AccessReady && access.party.kycStatus == 'not_submitted'
        ? HomeAction.startVerification
        : HomeAction.resumeVerification,
};

class _HomeWalletOverviewState extends State<HomeWalletOverview> {
  bool _localHidden = false;
  bool get hidden => widget.hideAmounts ?? _localHidden;

  void _togglePrivacy() {
    final next = !hidden;
    if (widget.onPrivacyChanged case final change?) {
      change(next);
    } else {
      setState(() => _localHidden = next);
    }
  }
  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final scope = context.watch<FinancialScope>();
    final access = context.watch<AccessBloc>().state;
    final auth = context.watch<AuthBloc>();
    final session = auth.state;
    final accountId =
        session is AuthAuthenticated && auth.isCurrentSession(session.account)
        ? session.account.accountId
        : null;
    final allowed =
        access is AccessReady &&
        access.account.id == accountId &&
        access.canOpenWalletCommands;
    return BlocBuilder<ReadBloc<WalletSnapshot>, ReadState<WalletSnapshot>>(
      bloc: scope.wallet,
      builder: (context, wallet) {
        if (wallet is ReadFailed<WalletSnapshot> &&
            refusedForKyc(context, wallet.error)) {
          return const InvestorCompactPanel(child: KycRequired());
        }
        // No empty panel while the first read is on its way.
        if (wallet is ReadLoading<WalletSnapshot>) {
          return const SizedBox.shrink();
        }
        if (wallet is! ReadReady<WalletSnapshot>) {
          return InvestorCompactPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (wallet is ReadFailed<WalletSnapshot>)
                  Text(copy.homeBalanceUnknown),
                InvestorReadView<WalletSnapshot>(
                  bloc: scope.wallet,
                  builder: (_) => const SizedBox.shrink(),
                ),
              ],
            ),
          );
        }
        final w = wallet.value;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _emerald(context, w, allowed),
            if (w.withdrawalRestricted)
              InvestorNotice(
                message: copy.withdrawalsRestricted,
                tone: ShehnatCalloutTone.attention,
              ),
            if (!w.financialExecutionEnabled)
              InvestorNotice(message: copy.homeFundsUnavailable),
          ],
        );
      },
    );
  }

  Widget _emerald(
    BuildContext context,
    WalletSnapshot w,
    bool allowed,
  ) {
    final copy = InvestorStrings.of(context);
    final base = Theme.of(context);
    final t = ShehnatTokens.of(context);
    // Everything inside reads on the deep-emerald surface.
    final onEmerald = base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: t.signatureInk,
        displayColor: t.signatureInk,
      ),
      iconTheme: base.iconTheme.copyWith(color: t.signatureAccent),
      extensions: [
        t.copyWith(
          ink: t.signatureInk,
          inkMuted: t.signatureMuted,
          surface: t.signatureBg,
          line: t.signatureLine,
          lineStrong: t.signatureLine,
          primary: t.signatureAccent,
          onPrimary: t.onSignatureAccent,
          primaryHover: t.signatureAccent,
        ),
      ],
    );
    return Theme(
      data: onEmerald,
      child: Builder(
        builder: (context) {
          final text = Theme.of(context).textTheme;
          return Material(
            color: t.signatureBg,
            borderRadius: BorderRadius.circular(ShehnatRadius.panel),
            child: Stack(
              children: [
              Padding(
              // The top leaves room for the eye in the corner.
              padding: const EdgeInsets.fromLTRB(20, 40, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final showArt =
                          constraints.maxWidth >= 240 &&
                          MediaQuery.textScalerOf(context).scale(16) <= 24;
                      final balance = usdFromCents(w.walletBalanceCents);
                      // Cream sets the green wallet off the green card.
                      const art = DecoratedBox(
                        decoration: BoxDecoration(
                          color: Color(0xFFF6F0DF),
                          shape: BoxShape.circle,
                        ),
                        child: Padding(
                          padding: EdgeInsets.all(ShehnatSpace.space1),
                          child: InvestorDecorativeMotion(
                            child: InvestorHeroArt(
                              InvestorIllustration.wallet,
                              key: Key('home-wallet-art'),
                              size: 96,
                            ),
                          ),
                        ),
                      );
                      return SizedBox(
                        // The same height either way, so hiding the balance
                        // does not move the card.
                        height: showArt ? 112 : 68,
                        child: Stack(
                          children: [
                            if (hidden)
                              Semantics(
                                key: const Key('home-wallet-hidden'),
                                container: true,
                                label: copy.homeWalletHidden,
                                child: const SizedBox.expand(),
                              )
                            else
                              Row(
                                spacing: ShehnatSpace.space1,
                                children: [
                                  Expanded(
                                    child: Center(
                                      child: SizedBox(
                                        height: 68,
                                        width: double.infinity,
                                        child: Semantics(
                                          container: true,
                                          label: copy.availableBalance(balance),
                                          excludeSemantics: true,
                                          child: ShehnatFitText(
                                            balance,
                                            style: text.displaySmall?.copyWith(
                                              fontSize: 56,
                                              height: 1.2,
                                              fontWeight: FontWeight.w700,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (showArt)
                                    const SizedBox(width: 112, height: 112),
                                ],
                              ),
                            if (showArt)
                              Positioned.fill(
                                child: AnimatedAlign(
                                  duration:
                                      MediaQuery.disableAnimationsOf(context)
                                      ? Duration.zero
                                      : const Duration(milliseconds: 220),
                                  curve: Curves.easeOutCubic,
                                  alignment: hidden
                                      ? Alignment.center
                                      : AlignmentDirectional.centerEnd,
                                  child: art,
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                  if (!hidden) _overview(context, w),
                  if (allowed) ...[
                    const SizedBox(height: ShehnatSpace.space2),
                    LayoutBuilder(
                      builder: (context, bounds) {
                        final actions = <Widget>[
                          ShehnatButton(
                            label: copy.addFunds,
                            variant: ShehnatButtonVariant.signature,
                            onPressed: () => context.push('/wallet/add'),
                          ),
                          if (!w.withdrawalRestricted)
                            ShehnatButton(
                              label: copy.withdraw,
                              variant: ShehnatButtonVariant.secondary,
                              onPressed: () => context.push('/wallet/withdraw'),
                            ),
                        ];
                        final stacked = bounds.maxWidth < 300 ||
                            MediaQuery.textScalerOf(context).scale(16) > 22;
                        return stacked
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                spacing: ShehnatSpace.space2,
                                children: actions,
                              )
                            : Row(
                                spacing: ShehnatSpace.space2,
                                children: [
                                  for (final action in actions)
                                    Expanded(child: action),
                                ],
                              );
                      },
                    ),
                  ],
                ],
              ),
              ),
              PositionedDirectional(
                top: 0,
                end: 0,
                child: IconButton(
                  key: const Key('home-wallet-privacy'),
                  color: t.signatureAccent,
                  tooltip: hidden ? copy.homePrivacyShow : copy.homePrivacyHide,
                  icon: Icon(
                    hidden
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: _togglePrivacy,
                ),
              ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _overview(BuildContext context, WalletSnapshot w) {
    final copy = InvestorStrings.of(context);
    return BlocBuilder<ReadBloc<PortfolioData>, ReadState<PortfolioData>>(
      bloc: context.read<FinancialScope>().portfolio,
      builder: (context, state) {
        final portfolio = state is ReadReady<PortfolioData>
            ? state.value
            : null;
        // Capital in shipments that have not settled.
        final held = portfolio?.items
            .where((h) => h.status == 'live')
            .fold(
              BigInt.zero,
              (sum, h) => sum + BigInt.parse(h.netContributedCents),
            );
        return BlocBuilder<ReadBloc<PostedReturnsSummary>, ReadState<PostedReturnsSummary>>(
          bloc: context.read<FinancialScope>().postedReturnsSummary,
          builder: (context, returns) {
            // Nothing is shown for a zero, only for figures and failures.
            final items = [
            if (state is! ReadLoading<PortfolioData> &&
                (held != BigInt.zero || portfolio?.hasMore == true))
              ShehnatDisplayValue(
                portfolio?.hasMore == true
                    ? copy.homeHoldingsPartial
                    : copy.homeHoldings,
                held == null ? '—' : usdFromCents('$held'),
                numeric: true,
              ),
            if (returns is ReadReady<PostedReturnsSummary> &&
                BigInt.parse(returns.value.profitLossCents) != BigInt.zero)
              ShehnatDisplayValue(
                copy.infoPostedProfitLoss,
                usdFromCents(returns.value.profitLossCents),
                numeric: true,
                onTap: () => context.go('/portfolio?statement=posted'),
                actionLabel: copy.viewPostedSettlements,
              )
            else if (returns is ReadFailed<PostedReturnsSummary>)
              ShehnatDisplayValue(
                copy.homeSettlements,
                copy.homePostedUnavailable,
                onTap: () => context.go('/portfolio?statement=posted'),
                actionLabel: copy.viewPostedSettlements,
              ),
            // Money on hold explains a lower available balance.
            if (w.withdrawalHoldCents != '0')
              ShehnatDisplayValue(
                copy.withdrawalBalance,
                usdFromCents(w.withdrawalHoldCents),
                numeric: true,
              ),
            if (w.complianceHoldCents != '0')
              ShehnatDisplayValue(
                copy.complianceBalance,
                usdFromCents(w.complianceHoldCents),
                numeric: true,
              ),
            ];
            if (items.isEmpty) return const SizedBox.shrink();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Divider(color: ShehnatTokens.of(context).line, height: 1),
                ShehnatMetricGroup(inline: true, items: items),
              ],
            );
          },
        );
      },
    );
  }
}


