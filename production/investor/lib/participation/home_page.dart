import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';


import 'package:shehnat_investor/features/home/presentation/home_holdings_summary.dart';
import 'package:shehnat_investor/features/home/presentation/home_opportunities.dart';
import 'package:shehnat_investor/features/home/presentation/home_overview.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart'
    show
        BlocBuilder,
        ReadContext,
        WatchContext;
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/demo/demo_controls.dart';
import 'package:shehnat_investor/widgets/trade_art.dart';

import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/features/settings/presentation/investor_preferences_cubit.dart';


import 'data.dart'
    show
        PortfolioData;
import 'journey_page.dart';


class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  FinancialScope? _privacyScope;
  bool? _lastDefaultHide;
  bool _hideAmounts = false;

  @override
  Widget build(BuildContext c) {
    final auth = c.watch<AuthBloc>();
    final session = auth.state;
    if (session is! AuthAuthenticated ||
        !auth.isCurrentSession(session.account)) {
      return const SizedBox.shrink();
    }
    final scope = c.watch<FinancialScope>();
    if (scope.isClosed) return const SizedBox.shrink();
    final defaultHide =
        c.watch<InvestorPreferencesCubit?>()?.state.hideBalanceByDefault ??
        false;
    if (!identical(_privacyScope, scope) || _lastDefaultHide != defaultHide) {
      _privacyScope = scope;
      _lastDefaultHide = defaultHide;
      _hideAmounts = defaultHide;
    }
    final access = c.watch<AccessBloc>().state;
    final knownUnverified =
        access is AccessReady &&
        access.account.id == session.account.accountId &&
        access.account.accountType == 'customer' &&
        access.account.partyId == access.party.id &&
        access.party.kycStatus != 'approved';
    return JourneyPage(
      id: 'DASH-01',
      title: InvestorStrings.of(c).homeBrand,
      appBarLogo: _appBarLogo(c),
      actions: const [HomeNotificationBell()],
      pullToRefresh: true,
      refresh: () {
        scope.refreshDashboardReads();
        final portfolio = scope.portfolio.state;
        if (portfolio is ReadReady<PortfolioData>) {
          for (final holding
              in portfolio.value.items
                  .where((h) => h.status == 'live')
                  .take(homePreviewHoldings)) {
            scope
                .progress(holding.id, versionId: holding.versionId)
                .add(const ReadRequested());
          }
        }
      },
      child: LayoutBuilder(
        builder: (context, bounds) {
          final account = <Widget>[
            const HomeGreeting(),
            const SizedBox(height: ShehnatSpace.space3),
            HomeWalletOverview(
              key: ObjectKey(scope),
              hideAmounts: _hideAmounts,
              onPrivacyChanged: (hidden) {
                if (scope.isClosed || !identical(_privacyScope, scope)) return;
                setState(() => _hideAmounts = hidden);
              },
            ),
            sectionGap,
            if (c.read<DemoEntry?>() case final entry?
                when entry.showOnHome(knownUnverified: knownUnverified)) ...[
              DemoInvitationCard(onPressed: entry.enter),
              sectionGap,
            ],
            const HomeNextAction(),
            HomeHoldingsSummary(hideAmounts: _hideAmounts),
          ];
          final history = <Widget>[
            BlocBuilder<ReadBloc<WalletSnapshot>, ReadState<WalletSnapshot>>(
              bloc: scope.wallet,
              builder: (context, wallet) => HomePostedOverview(
                hideAmounts: _hideAmounts,
                shownInWallet: wallet is! ReadFailed<WalletSnapshot>,
              ),
            ),
          ];
          final wide =
              bounds.maxWidth >= 900 &&
              MediaQuery.textScalerOf(context).scale(16) <= 22;
          if (!wide) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...account,
                const HomeOpportunities(),
                sectionGap,
                ...history,
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: ShehnatSpace.space3,
            children: [
              SizedBox(
                width: 400,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [...account, ...history],
                ),
              ),
              const Expanded(child: HomeOpportunities(grid: true)),
            ],
          );
        },
      ),
    );
  }

  Widget _appBarLogo(BuildContext context) {
    final logo = Image.asset(
      'assets/images/logo.png',
      package: 'shehnat_ui',
      width: 88,
      height: 88,
      semanticLabel: 'Shehnat Halal Investments',
    );
    if (Theme.of(context).brightness == Brightness.dark) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(padding: const EdgeInsets.all(4), child: logo),
      );
    }
    return logo;
  }
}
