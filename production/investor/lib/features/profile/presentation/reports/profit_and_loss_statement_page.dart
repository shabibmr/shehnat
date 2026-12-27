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
import 'package:shehnat_ui/shehnat_ui.dart';

/// The profit and loss for a period, set out as a statement. The settlements
/// behind it are listed on the gains and losses page.
class ProfitAndLossStatementPage extends StatefulWidget {
  const ProfitAndLossStatementPage({super.key});

  @override
  State<ProfitAndLossStatementPage> createState() =>
      _ProfitAndLossStatementPageState();
}

class _ProfitAndLossStatementPageState
    extends State<ProfitAndLossStatementPage> {
  PeriodDays _period = PeriodDays.monthToDate();
  String? _exportError;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final scope = context.watch<FinancialScope>();
    return JourneyPage(
      id: 'PROF-10',
      title: copy.screenTitle('PROF-10'),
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
              builder: (returns) => _statement(context, summary, returns),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statement(
    BuildContext context,
    PostedReturnsSummary summary,
    PostedReturns returns,
  ) {
    final copy = InvestorStrings.of(context);
    if (postedStatementAgreement(summary, returns) ==
        PostedStatementAgreement.conflict) {
      return ShehnatCallout(
        message: copy.postedStatementConflict,
        tone: ShehnatCalloutTone.attention,
      );
    }
    var capital = BigInt.zero, payout = BigInt.zero;
    var count = 0;
    // Keyed by yyyy-mm.
    final months = <String, BigInt>{};
    for (final row in returns.items) {
      if (!_period.contains(row.postedAt)) continue;
      count++;
      capital += BigInt.parse(row.capitalCents);
      payout += BigInt.parse(row.payoutCents);
      final month = row.postedAt.substring(0, 7);
      months[month] =
          (months[month] ?? BigInt.zero) + BigInt.parse(row.profitLossCents);
    }
    if (count == 0 && !returns.hasMore) {
      return ShehnatEmptyState(
        illustration: ShehnatArt.portfolio,
        title: summary.allocationCount == '0' && returns.items.isEmpty
            ? copy.noPostedSettlements
            : copy.reportNoMatchingRows,
      );
    }
    final net = payout - capital;
    // A part-loaded list would understate every figure.
    String money(BigInt cents) =>
        returns.hasMore ? '—' : usdFromCents(cents.toString());
    final tokens = ShehnatTokens.of(context);
    final text = Theme.of(context).textTheme;
    final netColor = returns.hasMore
        ? tokens.ink
        : net.isNegative
        ? tokens.statusNegative
        : tokens.statusPositive;

    Widget line(String label, String value, {bool total = false, Color? color}) {
      final style = (total ? text.titleMedium : text.bodyMedium)?.copyWith(
        fontWeight: total ? FontWeight.w700 : null,
        color: color ?? tokens.ink,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
      return MergeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: ShehnatSpace.space2,
            children: [
              Text(label, style: style?.copyWith(color: tokens.ink)),
              Text(value, textDirection: TextDirection.ltr, style: style),
            ],
          ),
        ),
      );
    }

    Widget card(String title, List<Widget> lines) => Material(
      color: tokens.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ShehnatRadius.card),
        side: BorderSide(color: tokens.line),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                title,
                style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            ...lines,
          ],
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: ShehnatSpace.space2,
      children: [
        card(
          copy.profitAndLossPeriod(
            formatDateText(_period.fromIso),
            formatDateText(_period.toIso),
          ),
          [
            line(copy.infoRecordedPayout, money(payout)),
            line(copy.lessCapitalInvested, money(-capital)),
            Divider(color: tokens.line),
            line(
              copy.netProfitOrLossLabel,
              money(net),
              total: true,
              color: netColor,
            ),
            line(
              copy.returnOnCapital,
              returns.hasMore
                  ? '—'
                  : '${((net * BigInt.from(10000) ~/ capital).toInt() / 100).toStringAsFixed(2)}%',
              color: netColor,
            ),
            line(copy.allocationCountLabel, returns.hasMore ? '—' : '$count'),
          ],
        ),
        if (!returns.hasMore)
          card(copy.byMonth, [
            for (final entry in months.entries)
              line(
                MaterialLocalizations.of(
                  context,
                ).formatMonthYear(DateTime.parse('${entry.key}-01')),
                money(entry.value),
              ),
          ]),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            onPressed: () => context.push('/profile/gains-and-losses'),
            child: Text(copy.openPostedBreakdown),
          ),
        ),
      ],
    );
  }
}
