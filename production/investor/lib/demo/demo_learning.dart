import 'package:shehnat_investor/l10n/experience_copy.dart';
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
    subtitle: Text(recorded ? ExperienceCopy.recorded : ExperienceCopy.notRecorded),
  );

  @override
  Widget build(BuildContext context) {
    final result = HypotheticalNetResult.calculate(_amount.text, _rate.text);
    final progress = widget.snapshot;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const InvestorDimensionArt(InvestorDimension.demoJourney, size: 72),
      const ShehnatHeading(ExperienceCopy.practiceTitle),
      const Text(ExperienceCopy.practiceScope),
      ShehnatPanel(child: Column(children: [
        _step(ExperienceCopy.demoContribution, progress.contributed),
        _step(ExperienceCopy.demoFunding, progress.funded),
        _step(ExperienceCopy.demoMilestones, progress.stages.isNotEmpty),
        if (progress.stages.isNotEmpty)
          Text(ExperienceCopy.recordedStages(progress.stages)),
        _step(ExperienceCopy.demoSettlement, progress.posted),
      ])),
      Text(progress.contributed
        ? ExperienceCopy.viewPractice
        : ExperienceCopy.startPractice),
      const SizedBox(height: 16),
      const ShehnatHeading(ExperienceCopy.calculator),
      const Text(ExperienceCopy.calculatorScope),
      TextField(key: const Key('hypothetical-amount'), controller: _amount,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(labelText: ExperienceCopy.hypotheticalAmount)),
      TextField(key: const Key('hypothetical-rate'), controller: _rate,
        keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(labelText: ExperienceCopy.illustrativeRate)),
      Wrap(spacing: 8, children: [
        for (final rate in ['-100', '-10', '0', '5'])
          TextButton(onPressed: () => setState(() => _rate.text = rate),
            child: Text(ExperienceCopy.rateExample(rate))),
      ]),
      if (result == null)
        const Text(ExperienceCopy.calculatorBounds)
      else
        Semantics(liveRegion: true, child: ShehnatPanel(child: Column(children: [
          InvestorMoneyFact(label: ExperienceCopy.hypotheticalChange, cents: result.change.toString(), currency: 'USD'),
          InvestorMoneyFact(label: ExperienceCopy.hypotheticalTotal, cents: result.total.toString(), currency: 'USD'),
        ]))),
      const Text(ExperienceCopy.rounding),
    ]);
  }
}
