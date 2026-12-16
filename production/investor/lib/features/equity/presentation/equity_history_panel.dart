import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:shehnat_investor/widgets/investor_art_panel.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';

import '../data/equity_statement.dart';
import '../data/equity_history_selection.dart';

class EquityHistoryPanel extends StatefulWidget {
  const EquityHistoryPanel({super.key, required this.statement});
  final EquityStatement statement;

  @override
  State<EquityHistoryPanel> createState() => _EquityHistoryPanelState();
}

class _EquityHistoryPanelState extends State<EquityHistoryPanel> {
  DateTime? _from;
  DateTime? _through;
  final _reference = TextEditingController();
  bool _newestFirst = false;

  @override
  void dispose() {
    _reference.dispose();
    super.dispose();
  }

  Future<void> _choose(bool start) async {
    final now = DateTime.now().toUtc();
    final today = DateTime(now.year, now.month, now.day);
    final first = DateTime(1900);
    final last = DateTime(9999, 12, 31);
    final selected = await showDatePicker(
      context: context,
      initialDate: (start ? _from : _through) ?? today,
      firstDate: first,
      lastDate: last,
    );
    if (!mounted || selected == null) return;
    setState(() {
      if (start) {
        _from = selected;
        if (_through != null && selected.isAfter(_through!)) _through = null;
      } else {
        _through = selected;
        if (_from != null && selected.isBefore(_from!)) _from = null;
      }
    });
  }

  String _label(DateTime? date, InvestorStrings strings) => date == null
      ? strings.equityHistoryAnyDate
      : '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final strings = InvestorStrings.of(context);
    final selection = EquityHistorySelection(
      widget.statement,
      from: _from,
      through: _through,
      reference: _reference.text,
      newestFirst: _newestFirst,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InvestorCompactPanel(
          title: strings.infoEquityHistoryFilters,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _reference,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: strings.equityHistoryReferenceSearch,
                ),
              ),
              Material(
                type: MaterialType.transparency,
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(strings.equityHistorySort),
                  value: _newestFirst,
                  onChanged: (value) => setState(() => _newestFirst = value),
                ),
              ),
              Wrap(
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: () => _choose(true),
                    child: Text(
                      strings.equityHistoryFrom(_label(_from, strings)),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _choose(false),
                    child: Text(
                      strings.equityHistoryThrough(_label(_through, strings)),
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() {
                      _from = null;
                      _through = null;
                    }),
                    child: Text(strings.equityHistoryClear),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: ShehnatSpace.space2),
        if (_from != null ||
            _through != null ||
            _reference.text.trim().isNotEmpty) ...[
          ShehnatSummaryCard(
            title: strings.infoEquityHistoryFilters,
            primary: ShehnatDisplayValue(
              strings.infoMatchingLoadedAmount,
              usdFromCents(selection.totalCents),
              numeric: true,
            ),
            metrics: [
              ShehnatDisplayValue(
                strings.infoMatchingLoadedRecords,
                '${selection.rows.length}',
                numeric: true,
              ),
            ],
            metadata: const [],
          ),
          if (selection.rows.isEmpty) Text(strings.equityHistoryNoMatches),
        ],
        for (final row in selection.rows)
          Padding(
            padding: const EdgeInsets.only(bottom: ShehnatSpace.space1),
            child: InvestorCompactPanel(
              key: ValueKey(row.id),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ShehnatTransactionTile(
                    title: strings.infoRecordedDistribution,
                    amount: usdFromCents(row.amountCents),
                    timestamp: strings.journalTime(
                      formatInstantText(context, row.postedAt),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
