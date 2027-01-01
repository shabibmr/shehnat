import 'package:shehnat_investor/widgets/gold_border.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_state.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/features/settings/presentation/investor_preferences_cubit.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/widgets/investor_art_panel.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_investor/widgets/kyc_required.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// Dedicated flat ledger KPI header for the Wallet screen (distinct from Home).
class WalletSummaryHeader extends StatefulWidget {
  const WalletSummaryHeader({super.key});

  @override
  State<WalletSummaryHeader> createState() => _WalletSummaryHeaderState();
}

class _WalletSummaryHeaderState extends State<WalletSummaryHeader> {
  bool? _lastDefaultHide;
  bool _hidden = false;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final scope = context.watch<FinancialScope>();
    final defaultHide =
        context
            .watch<InvestorPreferencesCubit?>()
            ?.state
            .hideBalanceByDefault ??
        false;
    if (_lastDefaultHide != defaultHide) {
      _lastDefaultHide = defaultHide;
      _hidden = defaultHide;
    }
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
          spacing: ShehnatSpace.space3,
          children: [
            _kpiStrip(context, w, copy),
            if (allowed) _actions(context, w, copy),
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

  Widget _kpiStrip(
    BuildContext context,
    WalletSnapshot w,
    InvestorStrings copy,
  ) {
    final t = ShehnatTokens.of(context);
    final text = Theme.of(context).textTheme;
    final balance = usdFromCents(w.walletBalanceCents);
    final withdrawalHoldNonZero = w.withdrawalHoldCents != '0';
    final complianceHoldNonZero = w.complianceHoldCents != '0';

    Widget holdCell(String label, String cents, bool attention) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 2,
      children: [
        Text(label, style: text.labelMedium?.copyWith(color: t.inkMuted)),
        Text(
          _hidden ? '••••' : usdFromCents(cents),
          textAlign: TextAlign.end,
          style: text.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: attention && !_hidden ? t.statusAttention : t.ink,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );

    return Material(
      color: t.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ShehnatRadius.card),
        side: GoldBorders.side,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 4,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        copy.availableWalletBalance,
                        style: text.labelMedium?.copyWith(color: t.inkMuted),
                      ),
                    ),
                    IconButton(
                      key: const Key('wallet-privacy'),
                      tooltip: _hidden
                          ? copy.homePrivacyShow
                          : copy.homePrivacyHide,
                      onPressed: () => setState(() => _hidden = !_hidden),
                      icon: Icon(
                        _hidden
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: SizedBox(
                    height: 44,
                    child: _hidden
                        ? Semantics(
                            key: const Key('wallet-hidden'),
                            container: true,
                            label: copy.homeWalletHidden,
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: Text(
                                '••••••',
                                style: text.headlineLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          )
                        : Semantics(
                            container: true,
                            label: copy.availableBalance(balance),
                            excludeSemantics: true,
                            child: ShehnatFitText(
                              balance,
                              style: text.headlineLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: t.line),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: LayoutBuilder(
              builder: (context, bounds) {
                final stacked =
                    bounds.maxWidth < 300 ||
                    MediaQuery.textScalerOf(context).scale(16) > 22;
                final withdrawal = holdCell(
                  copy.withdrawalBalance,
                  w.withdrawalHoldCents,
                  withdrawalHoldNonZero,
                );
                final compliance = holdCell(
                  copy.complianceBalance,
                  w.complianceHoldCents,
                  complianceHoldNonZero,
                );
                if (stacked) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 10,
                    children: [withdrawal, compliance],
                  );
                }
                return Row(
                  spacing: 16,
                  children: [
                    Expanded(child: withdrawal),
                    Container(width: 1, height: 34, color: t.line),
                    Expanded(child: compliance),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _actions(
    BuildContext context,
    WalletSnapshot w,
    InvestorStrings copy,
  ) => LayoutBuilder(
    builder: (context, bounds) {
      final buttons = <Widget>[
        ShehnatButton(
          label: copy.addFunds,
          variant: ShehnatButtonVariant.primary,
          onPressed: () => context.push('/wallet/add'),
        ),
        if (!w.withdrawalRestricted)
          ShehnatButton(
            label: copy.withdraw,
            variant: ShehnatButtonVariant.secondary,
            onPressed: () => context.push('/wallet/withdraw'),
          ),
        ShehnatButton(
          label: copy.bankAccounts,
          variant: ShehnatButtonVariant.secondary,
          onPressed: () => context.push('/profile/bank-accounts'),
        ),
      ];
      final stacked =
          bounds.maxWidth < 320 ||
          MediaQuery.textScalerOf(context).scale(16) > 22;
      if (stacked) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: ShehnatSpace.space2,
          children: buttons,
        );
      }
      return Row(
        spacing: ShehnatSpace.space2,
        children: [for (final button in buttons) Expanded(child: button)],
      );
    },
  );
}
