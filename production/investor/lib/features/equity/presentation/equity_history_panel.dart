import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/money.dart';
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

  String _label(DateTime? date) => date == null
      ? 'Any date'
      : '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final selection = EquityHistorySelection(widget.statement, from: _from, through: _through);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Filter loaded distributions by UTC posting date. Results are not a complete period statement.'),
        Wrap(
          spacing: 8,
          children: [
            TextButton(onPressed: () => _choose(true), child: Text('From: ${_label(_from)}')),
            TextButton(onPressed: () => _choose(false), child: Text('Through: ${_label(_through)}')),
            TextButton(onPressed: () => setState(() { _from = null; _through = null; }), child: const Text('Clear dates')),
          ],
        ),
        if (_from != null || _through != null) ...[
          Text('Matching loaded records: ${selection.rows.length}'),
          Text('Matching loaded amount: ${usdFromCents(selection.totalCents)}'),
          if (selection.rows.isEmpty) const Text('No matching loaded records. Other pages may contain matches.'),
        ],
        for (final row in selection.rows)
          ShehnatPanel(title: usdFromCents(row.amountCents), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Text(row.postedAt), SelectableText('Distribution: ${row.id}'), SelectableText('Ledger: ${row.journalId}')],
          )),
      ],
    );
  }
}
