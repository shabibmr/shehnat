import 'package:flutter_bloc/flutter_bloc.dart' show ReadContext, WatchContext;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/features/profile/presentation/reports/statement_header.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/participation/journey_page.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_investor/widgets/shared.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// Posted gains and losses under the Account tab: a period, its settlements and
/// their totals.
class GainsAndLossesPage extends StatefulWidget {
  const GainsAndLossesPage({super.key});

  @override
  State<GainsAndLossesPage> createState() => _GainsAndLossesPageState();
}

class _GainsAndLossesPageState extends State<GainsAndLossesPage> {
  PeriodDays _period = PeriodDays.monthToDate();
  String? _exportError;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final scope = context.watch<FinancialScope>();
    return JourneyPage(
      id: 'PROF-09',
      title: copy.screenTitle('PROF-09'),
      pullToRefresh: true,
      refresh: () => context.read<FinancialScope>().refreshPortfolioReads(),
      actions: [
        StatementExportMenu(
          filePrefix: 'returns-statement',
          period: _period,
          onExport: (from, through, format) => context
              .read<InvestorApi>()
              .returnsStatement(from: from, through: through, format: format),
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
            bloc: scope.postedReturnsSummary,
            builder: (summary) => InvestorReadView(
              bloc: scope.postedReturns,
              hasMore: (value) => value.hasMore,
              builder: (returns) => _report(context, summary, returns),
            ),
          ),
        ],
      ),
    );
  }

  Widget _report(
    BuildContext context,
    PostedReturnsSummary summary,
    PostedReturns returns,
  ) {
    final copy = InvestorStrings.of(context);
    final agreement = postedStatementAgreement(summary, returns);
    if (agreement == PostedStatementAgreement.conflict) {
      return ShehnatCallout(
        message: copy.postedStatementConflict,
        tone: ShehnatCalloutTone.attention,
      );
    }
    final rows = [
      for (final row in returns.items)
        if (_period.contains(row.postedAt)) row,
    ];
    var gains = BigInt.zero, losses = BigInt.zero;
    for (final row in rows) {
      final result = BigInt.parse(row.profitLossCents);
      if (result.isNegative) {
        losses -= result;
      } else {
        gains += result;
      }
    }
    // A part-loaded list would understate the totals.
    DetailKpiTile tile(String label, BigInt cents) => DetailKpiTile(
      label,
      returns.hasMore ? '—' : usdFromCents(cents.toString()),
      side: AlignmentDirectional.centerEnd,
      shrinkValue: true,
    );
    final tiles = [
      tile(copy.totalGains, gains),
      tile(copy.totalLosses, losses),
      tile(copy.netProfitOrLossLabel, gains - losses),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: ShehnatSpace.space2,
      children: [
        if (rows.isEmpty)
          ShehnatEmptyState(
            illustration: ShehnatArt.portfolio,
            title: summary.allocationCount == '0' && returns.items.isEmpty
                ? copy.noPostedSettlements
                : copy.reportNoMatchingRows,
          )
        else
          _ReturnsTable(rows),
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
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            onPressed: () => context.push('/profile/profit-and-loss'),
            child: Text(copy.openProfitAndLossStatement),
          ),
        ),
      ],
    );
  }
}

class _ReturnsTable extends StatelessWidget {
  const _ReturnsTable(this.rows);
  final List<PostedReturn> rows;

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
    Widget whole(String value, {TextStyle? style, bool end = false}) =>
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: end
              ? AlignmentDirectional.centerEnd
              : AlignmentDirectional.centerStart,
          child: cell(value, style: style, end: end),
        );
    // The date opens the holding.
    Widget link(PostedReturn row) => Semantics(
      link: true,
      child: InkWell(
        onTap: () => context.push(
          holdingLocation(row.listingId, versionId: row.versionId),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: whole(
              formatDateText(row.postedAt.split('T').first),
              style: body?.copyWith(decoration: TextDecoration.underline),
            ),
          ),
        ),
      ),
    );

    return Material(
      type: MaterialType.transparency,
      child: Table(
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        border: TableBorder(
          horizontalInside: BorderSide(color: tokens.line),
          bottom: BorderSide(color: tokens.line),
        ),
        children: [
          TableRow(
            children: [
              cell(copy.statementDate, style: heading),
              cell(copy.infoCapital, style: heading, end: true),
              cell(copy.infoRecordedPayout, style: heading, end: true),
              cell(copy.statementResult, style: heading, end: true),
            ],
          ),
          for (final row in rows)
            TableRow(
              key: ValueKey(row.id),
              children: [
                link(row),
                whole(usdFromCents(row.capitalCents), end: true),
                whole(usdFromCents(row.payoutCents), end: true),
                whole(
                  usdFromCents(row.profitLossCents),
                  end: true,
                  style: body?.copyWith(
                    color: row.profitLossCents.startsWith('-')
                        ? tokens.statusNegative
                        : tokens.statusPositive,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
