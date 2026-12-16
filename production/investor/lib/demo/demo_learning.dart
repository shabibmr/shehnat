import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/widgets/investor_dimensions.dart';
import 'package:shehnat_investor/widgets/investor_financial.dart';
import 'demo_engine.dart';

/// Read-only projection of actual synthetic outcomes; no new engine commands.
final class DemoJourneySnapshot {
  const DemoJourneySnapshot({required this.contributed, required this.funded,
    required this.stages, required this.posted});
  final bool contributed, funded, posted;
  final List<int> stages;

  factory DemoJourneySnapshot.read(DemoEngine engine) {
    final rows = <({Json deal, Json contribution})>[
      for (final deal in engine.deals)
        for (final contribution in (deal['mine'] as List).cast<Json>())
          (deal: deal, contribution: contribution),
    ]..sort((a, b) {
      final time = (a.contribution['at'] as int).compareTo(b.contribution['at'] as int);
      return time != 0 ? time : (a.contribution['id'] as String)
          .compareTo(b.contribution['id'] as String);
    });
    if (rows.isEmpty) return const DemoJourneySnapshot(
      contributed: false, funded: false, stages: [], posted: false);
    final first = rows.first;
    final recorded = <int>[
      for (final row in (first.deal['milestones'] as List).cast<Json>())
        if (row['stage'] is int && (row['stage'] as int) >= 1 &&
            (row['stage'] as int) <= 5 && row['at'] is int)
          row['stage'] as int,
    ];
    return DemoJourneySnapshot(
      contributed: first.contribution['journalId'] is String,
      funded: first.deal['fundedAt'] is int,
      stages: List.unmodifiable(recorded.toSet().toList()..sort()),
      posted: first.deal['settledAt'] is int &&
          first.contribution['allocationId'] is String &&
          first.contribution['payout'] is int,
    );
  }
}

/// Hypothetical net-rate arithmetic, not the production or demo settlement
/// engine. Inputs are transient strings and all calculations use integer cents.
final class HypotheticalNetResult {
  const HypotheticalNetResult(this.amount, this.change, this.total);
  final BigInt amount, change, total;

  static BigInt? _hundredths(String input, {bool signed = false}) {
    final value = input.trim();
    final match = RegExp(signed
        ? r'^(-?)([0-9]{1,7})(?:\.([0-9]{1,2}))?$'
        : r'^()([0-9]{1,7})(?:\.([0-9]{1,2}))?$').firstMatch(value);
    if (match == null) return null;
    final scaled = BigInt.parse(match.group(2)!) * BigInt.from(100) +
        BigInt.parse((match.group(3) ?? '').padRight(2, '0'));
    return match.group(1) == '-' ? -scaled : scaled;
  }

  static HypotheticalNetResult? calculate(String amount, String rate) {
    final cents = _hundredths(amount);
    final basisPoints = _hundredths(rate, signed: true);
    if (cents == null || cents <= BigInt.zero || cents > BigInt.from(100000000) ||
        basisPoints == null || basisPoints.abs() > BigInt.from(10000)) return null;
    final product = cents * basisPoints;
    final magnitude = (product.abs() + BigInt.from(5000)) ~/ BigInt.from(10000);
    final change = product.isNegative ? -magnitude : magnitude;
    return HypotheticalNetResult(cents, change, cents + change);
  }
}

class DemoLearningPanel extends StatefulWidget {
  const DemoLearningPanel({super.key, required this.snapshot});
  final DemoJourneySnapshot snapshot;

  @override
  State<DemoLearningPanel> createState() => _DemoLearningPanelState();
}

class _DemoLearningPanelState extends State<DemoLearningPanel> {
  final _amount = TextEditingController(text: '1000');
  final _rate = TextEditingController(text: '5');
  @override
  void dispose() { _amount.dispose(); _rate.dispose(); super.dispose(); }

  Widget _step(String label, bool recorded) => ListTile(
    title: Text(label),
    subtitle: Text(recorded ? 'Recorded in this demo' : 'Not recorded yet'),
  );

  @override
  Widget build(BuildContext context) {
    final result = HypotheticalNetResult.calculate(_amount.text, _rate.text);
    final progress = widget.snapshot;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const InvestorDimensionArt(InvestorDimension.demoJourney, size: 72),
      const ShehnatHeading('Your first trade — pretend money'),
      const Text('Practice only. Use the existing demo Explore, contribution and Investments screens. This guide observes the synthetic engine; it does not execute a trade.'),
      ShehnatPanel(child: Column(children: [
        _step('Demo contribution recorded', progress.contributed),
        _step('Demo funding recorded', progress.funded),
        _step('Demo shipment milestones recorded', progress.stages.isNotEmpty),
        if (progress.stages.isNotEmpty)
          Text('Recorded shipment stages: ${progress.stages.join(', ')}'),
        _step('Demo settlement allocation recorded', progress.posted),
      ])),
      Text(progress.contributed
        ? 'Return to Investments to view the recorded demo trade. Progress depends on mock events, not a promised timetable.'
        : 'Return to Explore to choose a demo listing and review a pretend contribution.'),
      const SizedBox(height: 16),
      const ShehnatHeading('Hypothetical net-rate calculator'),
      const Text('Synthetic arithmetic only. Not a settlement quote, forecast, recommendation or calculation of service fees. The current demo engine generates profitable examples; loss, zero return and delay are explained here, not simulated as actual engine outcomes.'),
      TextField(key: const Key('hypothetical-amount'), controller: _amount,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(labelText: 'Hypothetical amount (USD)')),
      TextField(key: const Key('hypothetical-rate'), controller: _rate,
        keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(labelText: 'Illustrative net rate (%)')),
      Wrap(spacing: 8, children: [
        for (final rate in ['-100', '-10', '0', '5'])
          TextButton(onPressed: () => setState(() => _rate.text = rate),
            child: Text('$rate% example')),
      ]),
      if (result == null)
        const Text('Enter an amount above zero up to USD 1,000,000 and a rate from −100% to 100%, with at most two decimal places.')
      else
        Semantics(liveRegion: true, child: ShehnatPanel(child: Column(children: [
          InvestorMoneyFact(label: 'Hypothetical change', cents: result.change.toString(), currency: 'USD'),
          InvestorMoneyFact(label: 'Hypothetical total', cents: result.total.toString(), currency: 'USD'),
        ]))),
      const Text('Illustrations round to the nearest cent, with half cents away from zero. A delay changes timing and does not by itself determine gain or loss.'),
    ]);
  }
}
