import 'package:shehnat_investor/widgets/card_quantities.dart';
import 'package:shehnat_investor/widgets/investor_art_panel.dart';
import 'package:shehnat_investor/features/discovery/data/discovery_repository.dart';
import 'package:shehnat_investor/widgets/opportunity_card.dart';
import 'package:shehnat_investor/features/activity/presentation/account_activity_panel.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';


import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:shehnat_investor/features/home/presentation/home_overview.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart'
    show
        BlocBuilder,
        ReadContext,
        WatchContext;
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:go_router/go_router.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_investor/demo/demo_controls.dart';
import 'package:shehnat_investor/widgets/trade_art.dart';

import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';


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
    if (!identical(_privacyScope, scope)) {
      _privacyScope = scope;
      _hideAmounts = false;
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
      title: InvestorStrings.of(c).overview,
      actions: const [HomeNotificationBell()],
      refresh: () {
        scope.refreshDashboardReads();
        final portfolio = scope.portfolio.state;
        if (portfolio is ReadReady<PortfolioData>) {
          for (final holding
              in portfolio.value.items
                  .where((h) => h.status == 'live')
                  .take(3)) {
            scope
                .progress(holding.id, versionId: holding.versionId)
                .add(const ReadRequested());
          }
        }
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
          sectionGap,
          InvestorReadView(
            quietForKyc: true,
            bloc: c.watch<FinancialScope>().portfolio,
            builder: (p) {
              final summary = p.summary;
              final statusCounts = summary?.statusCounts;
              final active = p.items
                  .where((h) => h.status == 'live')
                  .take(3)
                  .toList();
              final gross =
                  summary?.contributedCents ??
                  p.items
                      .fold(
                        BigInt.zero,
                        (sum, h) => sum + BigInt.parse(h.contributedCents),
                      )
                      .toString();
              final refunds =
                  summary?.refundedCents ??
                  p.items
                      .fold(
                        BigInt.zero,
                        (sum, h) => sum + BigInt.parse(h.refundedCents),
                      )
                      .toString();
              final copy = InvestorStrings.of(c);
              return InvestorCompactPanel(
                title: summary == null
                    ? (p.hasMore
                          ? copy.portfolioLoadedPage
                          : copy.portfolioLoadedRecords)
                    : copy.yourShipments,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ShehnatMetricGroup(
                      minimumCellWidth: 120,
                      maxColumns: 2,
                      items: [
                        if (!_hideAmounts)
                          ShehnatDisplayValue(
                          copy.infoContributions,
                          usdFromCents(gross),
                          numeric: true,
                        ),
                        if (!_hideAmounts && refunds != '0')
                          ShehnatDisplayValue(
                            copy.recordedRefunds,
                            usdFromCents(refunds),
                            numeric: true,
                          ),
                        if (statusCounts != null && statusCounts.other != '0')
                          ShehnatDisplayValue(
                            copy.overviewOther,
                            statusCounts.other,
                            numeric: true,
                          ),
                      ],
                    ),
                    if (summary == null && p.hasMore)
                      Text(copy.partialSummaryMoreHoldingsAre),
                    if (summary?.holdingCount == '0' ||
                        (summary == null && !p.hasMore && p.items.isEmpty))
                      Text(copy.homeNoHoldings),
                    for (final holding in active)
                      DetailReadLease(
                        key: ValueKey((holding.id, holding.versionId)),
                        listingId: holding.id,
                        child: InvestorReadView(
                          quietForKyc: true,
                          bloc: scope.progress(
                            holding.id,
                            versionId: holding.versionId,
                          ),
                          builder: (progress) {
                            final when = progress.schedule?.revisedExpectedAt;
                            return Material(
                              type: MaterialType.transparency,
                              child: ListTile(
                                key: ValueKey(
                                  'dashboard-operational-${holding.id}',
                                ),
                                contentPadding: EdgeInsets.zero,
                                dense: true,
                                title: Text(holding.name),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (!_hideAmounts && holding.dealAmountCents != null)
                                      Text(
                                        copy.dealAmountUsd(
                                          usdAmountFromCents(holding.dealAmountCents!),
                                        ),
                                      ),
                                    CardQuantities([
                                      for (final card in active)
                                        (
                                          listingId: card.id,
                                          versionId: card.versionId,
                                        ),
                                    ], active.indexOf(holding)),
                                    _StageDots(stage: progress.stage),
                                    Text(listingStageName(copy, progress)),
                                    Text(
                                      when == null
                                          ? copy.infoCompletionUnavailable
                                          : copy.infoOperationalCompletion(
                                              formatDateText(when),
                                            ),
                                    ),
                                  ],
                                ),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () => c.go(
                                  holdingLocation(
                                    holding.id,
                                    versionId: holding.versionId,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    TextButton(
                      onPressed: () => c.go('/portfolio'),
                      child: Text(copy.viewAllHoldings),
                    ),
                  ],
                ),
              );
            },
          ),
          sectionGap,
          ShehnatSectionHeader(
            title: InvestorStrings.of(c).exploreOpportunities,
          ),
          const SizedBox(height: 16),
          InvestorReadView(
            quietForKyc: true,
            bloc: c.watch<FinancialScope>().listings,
            builder: (items) => items.isEmpty
                ? ShehnatEmptyState(
                    illustration: ShehnatArt.shipment,
                    title: InvestorStrings.of(c).noOpportunitiesAvailable,
                    body: InvestorStrings.of(c)
                        .newApprovedOpportunitiesWillAppear,
                  )
                : BlocBuilder<ReadBloc<DiscoveryOptions>,
                    ReadState<DiscoveryOptions>>(
                    bloc: scope.listingOptions,
                    builder: (context, metadata) {
                      final options = metadata is ReadReady<DiscoveryOptions>
                          ? metadata.value
                          : null;
                      return LayoutBuilder(
                        builder: (context, bounds) => SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 12,
                            children: [
                              for (final (index, item) in items.take(3).indexed)
                                SizedBox(
                                  key: ValueKey(item.id),
                                  width: bounds.maxWidth.clamp(0.0, 272.0).toDouble(),
                                  child: DetailReadLease(
                                    listingId: item.id,
                                    child: OpportunityCard(
                                      item,
                                      compact: true,
                                      categoryName: options?.categories[item.categoryId],
                                      origin: options?.countries[item.originCountryId],
                                      destination: options?.countries[item.destinationCountryId],
                                      quantities: CardQuantities([
                                        for (final card in items.take(3))
                                          (listingId: card.id, versionId: null),
                                      ], index),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          ShehnatButton(
            label: InvestorStrings.of(c).viewAllOpportunities,
            illustration: ShehnatArt.shipment,
            onPressed: () => c.go('/shipments'),
            variant: ShehnatButtonVariant.secondary,
          ),
          sectionGap,
          if (_hideAmounts)
            InvestorCompactPanel(
              title: InvestorStrings.of(c).postedStatementTitle,
              child: ShehnatButton(
                label: InvestorStrings.of(c).viewPostedSettlements,
                onPressed: () => c.go('/portfolio?statement=posted'),
                variant: ShehnatButtonVariant.secondary,
              ),
            )
          else
            BlocBuilder<ReadBloc<WalletSnapshot>, ReadState<WalletSnapshot>>(
              bloc: scope.wallet,
              builder: (context, wallet) => HomePostedOverview(
                showProfitLoss: wallet is! ReadReady<WalletSnapshot>,
              ),
            ),
          sectionGap,
          AccountActivityPanel(compact: true, hideAmounts: _hideAmounts),
        ],
      ),
    );
  }
}

/// Position along the seven shipment stages; the words beside it name it.
class _StageDots extends StatelessWidget {
  const _StageDots({required this.stage});
  final int stage;

  @override
  Widget build(BuildContext context) {
    final t = ShehnatTokens.of(context);
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          spacing: 4,
          children: [
            for (var i = 0; i <= 6; i++)
              Expanded(
                child: Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: i <= stage ? t.primary : t.surfaceSubtle,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
