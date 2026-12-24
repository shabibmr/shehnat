import 'package:shehnat_investor/widgets/investor_art_panel.dart';
import 'package:shehnat_investor/widgets/investor_hero_art.dart';
import 'package:shehnat_investor/widgets/investor_decorative_motion.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/demo/demo_controls.dart';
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
import 'package:shehnat_investor/features/portfolio/presentation/posted_statement.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/widgets/investor_companion.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_investor/widgets/kyc_required.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';

// Shareable widgets each live in a separately named part file.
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
  explore,
  active,
  posted,
  investments,
  demo,
}

/// Deterministic presentation, not a permission or investment recommendation.
/// Never infer an empty account from a failed or partial read.
HomeAction chooseHomeAction({
  required AccessState access,
  required String? accountId,
  required PortfolioData? portfolio,
  required PostedReturnsSummary? returns,
  required bool demo,
}) {
  final status = CompanionPresentation.fromAccess(access, accountId).status;
  final statusAction = switch (status) {
    CompanionStatus.checking ||
    CompanionStatus.unavailable => HomeAction.refresh,
    CompanionStatus.review => HomeAction.reviewStatus,
    CompanionStatus.correction => HomeAction.corrections,
    CompanionStatus.restricted => HomeAction.restricted,
    CompanionStatus.verification =>
      access is AccessReady && access.party.kycStatus == 'not_submitted'
          ? HomeAction.startVerification
          : HomeAction.resumeVerification,
    CompanionStatus.ready => null,
  };
  if (statusAction != null) return statusAction;
  if (demo) return HomeAction.demo;
  if (portfolio == null) return HomeAction.investments;
  final summary = portfolio.summary;
  if (summary?.holdingCount == '0' ||
      (summary == null && !portfolio.hasMore && portfolio.items.isEmpty)) {
    return HomeAction.explore;
  }
  if (portfolio.items.any((item) => item.status == 'live') ||
      (summary?.statusCounts?.live ?? '0') != '0') {
    return HomeAction.active;
  }
  return (returns?.allocationCount ?? '0') != '0'
      ? HomeAction.posted
      : HomeAction.investments;
}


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
    final theme = Theme.of(context).textTheme;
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
    final name = CompanionPresentation.fromAccess(access, accountId).name;
    return BlocBuilder<ReadBloc<WalletSnapshot>, ReadState<WalletSnapshot>>(
      bloc: scope.wallet,
      builder: (context, wallet) {
        if (wallet is ReadFailed<WalletSnapshot> &&
            refusedForKyc(context, wallet.error)) {
          return const InvestorCompactPanel(child: KycRequired());
        }
        Widget greeting([Color? color]) => Semantics(
          header: true,
          child: ShehnatFitText(
            name == null ? copy.homeHi : copy.homeHiName(name),
            style: theme.titleLarge?.copyWith(color: color),
          ),
        );
        if (wallet is! ReadReady<WalletSnapshot>) {
          return InvestorCompactPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                greeting(),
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
            _emerald(context, w, greeting, allowed),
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
    Widget Function([Color?]) greeting,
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
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: greeting(t.signatureInk)),
                      IconButton(
                        key: const Key('home-wallet-privacy'),
                        color: t.signatureAccent,
                        tooltip: hidden
                            ? copy.homePrivacyShow
                            : copy.homePrivacyHide,
                        icon: Icon(
                          hidden
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        onPressed: _togglePrivacy,
                      ),
                    ],
                  ),
                  const SizedBox(height: ShehnatSpace.space2),
                  if (hidden)
                    Text(
                      copy.homeWalletHidden,
                      key: const Key('home-wallet-hidden'),
                      textAlign: TextAlign.center,
                    )
                  else ...[
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final showArt = constraints.maxWidth >= 240 &&
                            MediaQuery.textScalerOf(context).scale(16) <= 24;
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  ShehnatFitText(
                                    copy.availableUsd,
                                    style: text.labelLarge?.copyWith(
                                      color: t.signatureAccent,
                                    ),
                                  ),
                                  ShehnatFitText(
                                    usdFromCents(w.walletBalanceCents),
                                    style: text.displaySmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (showArt) ...[
                              const SizedBox(width: ShehnatSpace.space1),
                              const InvestorDecorativeMotion(
                                child: InvestorHeroArt(
                                  InvestorIllustration.wallet,
                                  key: Key('home-wallet-art'),
                                  size: 92,
                                ),
                              ),
                            ],
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: ShehnatSpace.space2),
                    Divider(color: t.signatureLine, height: 1),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: _overview(context, w),
                    ),
                    Divider(color: t.signatureLine, height: 1),
                  ],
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
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: t.signatureAccent,
                    ),
                    onPressed: () => context.go('/wallet'),
                    child: ShehnatFitText(
                      copy.homeWalletOpen,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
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
        final counts = portfolio?.summary?.statusCounts;
        // Without server counts, only a complete list can be counted.
        String count(String status, String? known) =>
            known ??
            (portfolio == null || portfolio.hasMore
                ? '—'
                : '${portfolio.items.where((h) => h.status == status).length}');
        return BlocBuilder<ReadBloc<PostedReturnsSummary>, ReadState<PostedReturnsSummary>>(
          bloc: context.read<FinancialScope>().postedReturnsSummary,
          builder: (context, returns) => ShehnatMetricGroup(
          minimumCellWidth: 76,
          maxColumns: 3,
          centered: true,
          items: [
            ShehnatDisplayValue(
              portfolio?.hasMore == true
                  ? copy.homeHoldingsPartial
                  : copy.homeHoldings,
              held == null ? '—' : usdFromCents('$held'),
              numeric: true,
            ),
            if (returns is ReadReady<PostedReturnsSummary> &&
                returns.value.allocationCount != '0')
              ShehnatDisplayValue(
                copy.infoPostedProfitLoss,
                usdFromCents(returns.value.profitLossCents),
                numeric: true,
              )
            else
              ShehnatDisplayValue(
                copy.postedStatementTitle,
                switch (returns) {
                  ReadReady<PostedReturnsSummary>() => copy.noPostedSettlements,
                  ReadFailed<PostedReturnsSummary>() => copy.homePostedUnavailable,
                  _ => copy.loading,
                },
              ),
            ShehnatDisplayValue(
              copy.overviewActive,
              count('live', counts?.live),
              numeric: true,
            ),
            ShehnatDisplayValue(
              copy.overviewCompleted,
              count('completed', counts?.completed),
              numeric: true,
            ),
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
          ],
          ),
        );
      },
    );
  }
}


