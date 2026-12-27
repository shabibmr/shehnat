import 'package:flutter_bloc/flutter_bloc.dart' show ReadContext, WatchContext;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/features/portfolio/presentation/posted_allocation_figures.dart';
import 'package:shehnat_investor/features/profile/presentation/reports/statement_export_bar.dart';
import 'package:shehnat_investor/features/wallet_statement/domain/statement_period.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/participation/journey_page.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// Per-trade/holding posted gains and losses breakdown under the Account tab.
class GainsAndLossesPage extends StatefulWidget {
  const GainsAndLossesPage({super.key});

  @override
  State<GainsAndLossesPage> createState() => _GainsAndLossesPageState();
}

class _GainsAndLossesPageState extends State<GainsAndLossesPage> {
  final _from = TextEditingController();
  final _through = TextEditingController();
  String _outcome = '';
  StatementPeriod? _period;
  bool _invalidDates = false;

  @override
  void dispose() {
    _from.dispose();
    _through.dispose();
    super.dispose();
  }

  void _applyFilters(String outcome) {
    final from = isoFromTypedDate(_from.text);
    final through = isoFromTypedDate(_through.text);
    final period = StatementPeriod.parse(from, through);
    final invalid = (from.isNotEmpty || through.isNotEmpty) && period == null;
    setState(() {
      _invalidDates = invalid;
      if (!invalid) {
        _outcome = outcome;
        _period = period;
      }
    });
  }

  void _clearFilters() {
    _from.clear();
    _through.clear();
    setState(() {
      _outcome = '';
      _period = null;
      _invalidDates = false;
    });
  }

  List<PostedReturn> _filterRows(List<PostedReturn> items) {
    return [
      for (final row in items)
        if (_matches(row)) row,
    ];
  }

  bool _matches(PostedReturn row) {
    final pl = BigInt.tryParse(row.profitLossCents) ?? BigInt.zero;
    if (_outcome == 'gain' && pl <= BigInt.zero) return false;
    if (_outcome == 'loss' && pl >= BigInt.zero) return false;
    final period = _period;
    if (period != null) {
      final day = row.postedAt.length >= 10 ? row.postedAt.substring(0, 10) : '';
      if (day.isEmpty ||
          day.compareTo(period.from) < 0 ||
          day.compareTo(period.through) > 0) {
        return false;
      }
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final scope = context.watch<FinancialScope>();
    return JourneyPage(
      id: 'PROF-09',
      title: copy.screenTitle('PROF-09'),
      pullToRefresh: true,
      refresh: () => context.read<FinancialScope>().refreshPortfolioReads(),
      child: InvestorReadView(
        bloc: scope.postedReturnsSummary,
        builder: (summary) => InvestorReadView(
          bloc: scope.postedReturns,
          hasMore: (value) => value.hasMore,
          builder: (returns) {
            final agreement = postedStatementAgreement(summary, returns);
            if (summary.allocationCount == '0' &&
                returns.items.isEmpty &&
                agreement != PostedStatementAgreement.conflict) {
              return ShehnatEmptyState(
                illustration: ShehnatArt.portfolio,
                title: copy.noPostedSettlements,
              );
            }
            ShehnatDisplayValue amount(String label, String cents) =>
                ShehnatDisplayValue(label, usdFromCents(cents), numeric: true);
            final filtered = _filterRows(returns.items);
            final hasFilter = _outcome.isNotEmpty || _period != null;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: ShehnatSpace.space2,
              children: [
                Text(copy.gainsAndLossesSummaryNote),
                ShehnatSummaryCard(
                  title: copy.resultsTitle,
                  primary: amount(
                    copy.netProfitOrLossLabel,
                    summary.profitLossCents,
                  ),
                  metrics: [
                    amount(copy.infoCapital, summary.capitalCents),
                    amount(copy.infoRecordedPayout, summary.payoutCents),
                    ShehnatDisplayValue(
                      copy.allocationCountLabel,
                      summary.allocationCount,
                      numeric: true,
                    ),
                  ],
                ),
                if (agreement == PostedStatementAgreement.conflict)
                  ShehnatCallout(
                    message: copy.postedStatementConflict,
                    tone: ShehnatCalloutTone.attention,
                  )
                else ...[
                  Material(
                    type: MaterialType.transparency,
                    child: ExpansionTile(
                      title: Text(copy.infoStatementFilters),
                      initiallyExpanded: hasFilter,
                      tilePadding: EdgeInsets.zero,
                      shape: const Border(),
                      collapsedShape: const Border(),
                      childrenPadding: const EdgeInsets.only(
                        top: ShehnatSpace.space1,
                      ),
                      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(copy.gainsAndLossesLoadedFilterNote),
                        const SizedBox(height: ShehnatSpace.space1),
                        DropdownButton<String>(
                          key: const Key('gains-losses-outcome-filter'),
                          isExpanded: true,
                          value: _outcome,
                          items: [
                            DropdownMenuItem(
                              value: '',
                              child: Text(copy.reportAllResults),
                            ),
                            DropdownMenuItem(
                              value: 'gain',
                              child: Text(copy.reportGainsOnly),
                            ),
                            DropdownMenuItem(
                              value: 'loss',
                              child: Text(copy.reportLossesOnly),
                            ),
                          ],
                          onChanged: (value) => _applyFilters(value ?? ''),
                        ),
                        const SizedBox(height: ShehnatSpace.space2),
                        TextField(
                          key: const Key('gains-losses-from'),
                          controller: _from,
                          decoration: InputDecoration(
                            labelText: copy.fromDay,
                            hintText: copy.ddMmYyyy,
                          ),
                        ),
                        const SizedBox(height: ShehnatSpace.space2),
                        TextField(
                          key: const Key('gains-losses-through'),
                          controller: _through,
                          decoration: InputDecoration(
                            labelText: copy.throughDay,
                            hintText: copy.ddMmYyyy,
                            errorMaxLines: 4,
                            errorText: _invalidDates
                                ? copy.invalidPeriod
                                : null,
                          ),
                          onSubmitted: (_) => _applyFilters(_outcome),
                        ),
                        Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          children: [
                            TextButton(
                              onPressed: () => _applyFilters(_outcome),
                              child: Text(copy.applyFilters),
                            ),
                            TextButton(
                              onPressed: _clearFilters,
                              child: Text(copy.clearFilters),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (filtered.isEmpty)
                    ShehnatEmptyState(
                      illustration: ShehnatArt.portfolio,
                      title: copy.reportNoMatchingRows,
                    )
                  else
                    Material(
                      color: ShehnatTokens.of(context).surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(ShehnatRadius.card),
                        side: BorderSide(color: ShehnatTokens.of(context).line),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0; i < filtered.length; i++) ...[
                              if (i > 0) const Divider(),
                              PostedAllocationFigures(
                                filtered[i],
                                onTap: () => context.push(
                                  holdingLocation(
                                    filtered[i].listingId,
                                    versionId: filtered[i].versionId,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                ],
                StatementExportBar(
                  filePrefix: 'returns-statement',
                  onExport: (from, through, format) => context
                      .read<InvestorApi>()
                      .returnsStatement(
                        from: from,
                        through: through,
                        format: format,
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
          },
        ),
      ),
    );
  }
}
