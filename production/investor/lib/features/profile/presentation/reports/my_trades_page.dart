import 'package:flutter_bloc/flutter_bloc.dart'
    show BlocBuilder, ReadContext, WatchContext;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/features/profile/presentation/reports/statement_header.dart';
import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/participation/journey_page.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_investor/widgets/shared.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// Investor trades under the Account tab: a period, the shipments last invested
/// in during it and the net amount invested now.
class MyTradesPage extends StatefulWidget {
  const MyTradesPage({super.key});

  @override
  State<MyTradesPage> createState() => _MyTradesPageState();
}

class _MyTradesPageState extends State<MyTradesPage> {
  PeriodDays _period = PeriodDays.monthToDate();
  String? _exportError;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final scope = context.watch<FinancialScope>();
    return JourneyPage(
      id: 'PROF-08',
      title: copy.screenTitle('PROF-08'),
      pullToRefresh: true,
      refresh: () => context.read<FinancialScope>().refreshPortfolioReads(),
      actions: [
        StatementExportMenu(
          filePrefix: 'trades-statement',
          period: _period,
          onExport: (from, through, format) => context
              .read<InvestorApi>()
              .tradesStatement(from: from, through: through, format: format),
          onError: (message) => setState(() => _exportError = message),
        ),
      ],
      pinned: PeriodBar(
        period: _period,
        onChanged: (period) => setState(() {
          _period = period;
          _exportError = null;
        }),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: ShehnatSpace.space2,
        children: [
          if (_exportError != null) InvestorNotice(message: _exportError!),
          InvestorReadView(
            bloc: scope.portfolio,
            hasMore: (value) => value.hasMore,
            builder: (portfolio) {
              // The same rule the server uses for the exported file.
              final rows = [
                for (final holding in portfolio.items)
                  if (_period.contains(holding.lastContributionAt)) holding,
              ];
              final summary = portfolio.summary;
              final net =
                  BigInt.parse(
                    summary?.contributedCents ??
                        portfolio.loadedContributedCents,
                  ) -
                  BigInt.parse(
                    summary?.refundedCents ?? portfolio.loadedRefundedCents,
                  );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: ShehnatSpace.space2,
                children: [
                  _Settled(
                    scope: scope,
                    rows: rows,
                    netCents: net.toString(),
                    // Without server totals it covers loaded records only.
                    loadedOnly: summary == null,
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// The table with each shipment's posted result, where it is known, and the
/// totals under it.
class _Settled extends StatelessWidget {
  const _Settled({
    required this.scope,
    required this.rows,
    required this.netCents,
    required this.loadedOnly,
  });
  final FinancialScope scope;
  final List<Holding> rows;
  final String netCents;
  final bool loadedOnly;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    return BlocBuilder<
      ReadBloc<PostedReturnsSummary>,
      ReadState<PostedReturnsSummary>
    >(
      bloc: scope.postedReturnsSummary,
      builder: (context, summary) =>
          BlocBuilder<ReadBloc<PostedReturns>, ReadState<PostedReturns>>(
            bloc: scope.postedReturns,
            builder: (context, state) {
              final returns = state is ReadReady<PostedReturns>
                  ? state.value
                  : null;
              final conflict =
                  returns != null &&
                  summary is ReadReady<PostedReturnsSummary> &&
                  postedStatementAgreement(summary.value, returns) ==
                      PostedStatementAgreement.conflict;
              // A part-loaded list would understate what was received.
              final complete =
                  !conflict && returns != null && !returns.hasMore;
              final items = complete ? returns.items : const <PostedReturn>[];
              // Only the shipments in the table count towards the totals.
              final shown = {
                for (final holding in rows) (holding.id, holding.versionId),
              };
              String total(String Function(PostedReturn) cents) => !complete
                  ? '—'
                  : usdFromCents(
                      items
                          .where(
                            (r) => shown.contains((r.listingId, r.versionId)),
                          )
                          .fold(
                            BigInt.zero,
                            (sum, r) => sum + BigInt.parse(cents(r)),
                          )
                          .toString(),
                    );
              DetailKpiTile tile(String label, String value) => DetailKpiTile(
                label,
                value,
                side: AlignmentDirectional.centerEnd,
                shrinkValue: true,
              );
              final tiles = [
                tile(copy.totalProfit, total((r) => r.profitLossCents)),
                tile(copy.totalReceived, total((r) => r.payoutCents)),
                tile(copy.netInvested, usdFromCents(netCents)),
              ];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: ShehnatSpace.space2,
                children: [
                  if (conflict)
                    ShehnatCallout(
                      message: copy.postedStatementConflict,
                      tone: ShehnatCalloutTone.attention,
                    ),
                  if (rows.isEmpty)
                    ShehnatEmptyState(
                      illustration: ShehnatArt.shipment,
                      title: copy.noTradesRecorded,
                    )
                  else
                    _TradesTable(rows, items),
                  if (returns != null && returns.hasMore)
                    ShehnatButton(
                      label: copy.loadMore,
                      variant: ShehnatButtonVariant.secondary,
                      onPressed: () => scope.postedReturns.add(
                        const ReadMoreRequested(),
                      ),
                    ),
                  if (loadedOnly) Text(copy.loadedPortfolioTitle),
                  // Very large text gets a tile to a line.
                  if (MediaQuery.textScalerOf(context).scale(16) > 22)
                    ...tiles
                  else
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: ShehnatSpace.space1,
                        children: [for (final t in tiles) Expanded(child: t)],
                      ),
                    ),
                ],
              );
            },
          ),
    );
  }
}

class _TradesTable extends StatelessWidget {
  const _TradesTable(this.rows, this.returns);
  final List<Holding> rows;
  final List<PostedReturn> returns;

  /// A dash until the shipment has a posted settlement.
  String _sum(Holding holding, String Function(PostedReturn) cents) {
    final own = returns.where(
      (row) => row.listingId == holding.id && row.versionId == holding.versionId,
    );
    if (own.isEmpty) return '—';
    return usdFromCents(
      own
          .fold(BigInt.zero, (sum, row) => sum + BigInt.parse(cents(row)))
          .toString(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final tokens = ShehnatTokens.of(context);
    final text = Theme.of(context).textTheme;
    final heading = text.bodySmall?.copyWith(color: tokens.inkMuted);
    final body = text.bodySmall?.copyWith(
      color: tokens.ink,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    Widget cell(String value, {TextStyle? style, bool end = false}) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
      child: Text(
        value,
        style: style ?? body,
        textAlign: end ? TextAlign.end : TextAlign.start,
      ),
    );
    // Dates and amounts shrink rather than break across lines.
    Widget whole(String value, {bool end = false}) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: end
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: cell(value, end: end),
    );
    // The shipment name opens the holding.
    Widget link(Holding holding) => Semantics(
      link: true,
      child: InkWell(
        onTap: () => context.push(
          holdingLocation(holding.id, versionId: holding.versionId),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: cell(
              holding.name,
              style: body?.copyWith(decoration: TextDecoration.underline),
            ),
          ),
        ),
      ),
    );

    return Material(
      type: MaterialType.transparency,
      child: Table(
        columnWidths: const {
          0: FlexColumnWidth(5),
          1: FlexColumnWidth(6),
          2: FlexColumnWidth(5),
          3: FlexColumnWidth(5),
          4: FlexColumnWidth(5),
        },
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        border: TableBorder(
          horizontalInside: BorderSide(color: tokens.line),
          bottom: BorderSide(color: tokens.line),
        ),
        children: [
          TableRow(
            children: [
              cell(copy.statementDate, style: heading),
              cell(copy.statementShipment, style: heading),
              cell(copy.investedLabel, style: heading, end: true),
              cell(copy.statementProfitLoss, style: heading, end: true),
              cell(copy.statementReceived, style: heading, end: true),
            ],
          ),
          for (final holding in rows)
            TableRow(
              key: ValueKey((holding.id, holding.versionId)),
              children: [
                whole(
                  formatDateText(holding.lastContributionAt.split('T').first),
                ),
                // The status sits under the name, leaving room for amounts.
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    link(holding),
                    cell(
                      copy.listingStatus(holding.status),
                      style: heading,
                    ),
                  ],
                ),
                whole(usdFromCents(holding.netContributedCents), end: true),
                whole(_sum(holding, (r) => r.profitLossCents), end: true),
                whole(_sum(holding, (r) => r.payoutCents), end: true),
              ],
            ),
        ],
      ),
    );
  }
}
