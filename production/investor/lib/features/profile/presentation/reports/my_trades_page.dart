import 'package:flutter_bloc/flutter_bloc.dart' show ReadContext, WatchContext;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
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
                  if (rows.isEmpty)
                    ShehnatEmptyState(
                      illustration: ShehnatArt.shipment,
                      title: copy.noTradesRecorded,
                    )
                  else
                    _TradesTable(rows),
                  // Without server totals the figure covers loaded records only.
                  if (summary == null) Text(copy.loadedPortfolioTitle),
                  StatementTotalTile(
                    tile: DetailKpiTile(
                      copy.netInvested,
                      usdFromCents(net.toString()),
                      side: AlignmentDirectional.centerEnd,
                    ),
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

class _TradesTable extends StatelessWidget {
  const _TradesTable(this.rows);
  final List<Holding> rows;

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
          0: FlexColumnWidth(6),
          1: FlexColumnWidth(7),
          2: FlexColumnWidth(5),
          3: FlexColumnWidth(5),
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
              cell(copy.statementStatus, style: heading),
              cell(copy.investedLabel, style: heading, end: true),
            ],
          ),
          for (final holding in rows)
            TableRow(
              key: ValueKey((holding.id, holding.versionId)),
              children: [
                whole(
                  formatDateText(holding.lastContributionAt.split('T').first),
                ),
                link(holding),
                cell(copy.listingStatus(holding.status)),
                whole(usdFromCents(holding.netContributedCents), end: true),
              ],
            ),
        ],
      ),
    );
  }
}
