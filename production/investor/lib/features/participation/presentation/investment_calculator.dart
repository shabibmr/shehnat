import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shehnat_investor/widgets/investor_hero_art.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/features/participation/domain/investment_projection.dart';
import 'package:shehnat_investor/features/participation/presentation/bloc/investment_calculator_cubit.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/participation/data.dart';

String _usd(BigInt cents) => usdFromCents(cents.toString());
String _amount(BigInt cents) => usdEditableAmountFromCents(cents.toString());

class InvestmentCalculator extends StatefulWidget {
  const InvestmentCalculator({super.key, required this.detail, required this.funding});
  final ListingDetail detail;
  final CurrentFundingAllocation funding;

  @override
  State<InvestmentCalculator> createState() => _InvestmentCalculatorView();
}

class _InvestmentCalculatorView extends State<InvestmentCalculator> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: context.read<InvestmentCalculatorCubit>().state.amount,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _select(BigInt cents) {
    final text = _amount(cents);
    _controller.value = TextEditingValue(
      text: text, selection: TextSelection.collapsed(offset: text.length),
    );
    context.read<InvestmentCalculatorCubit>().changeAmount(text);
  }

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    ProjectionTerms terms;
    try {
      terms = ProjectionTerms.fromApproved(widget.detail, widget.funding);
    } on FormatException {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ShehnatSectionHeader(title: copy.calculatorTitle),
          Text(copy.calculatorUnavailable),
        ],
      );
    }
    return BlocBuilder<InvestmentCalculatorCubit, InvestmentCalculatorState>(
      builder: (context, state) {
        final cubit = context.read<InvestmentCalculatorCubit>();
        InvestmentProjection? p;
        InvestmentProjection? expected;
        InvestmentProjection? loss;
        var exceptional = false;
        try {
          p = cubit.evaluate(terms);
          expected = cubit.evaluate(terms, lossScenario: false);
          loss = cubit.evaluate(terms, lossScenario: true);
        } on ExceptionalProjectedLoss {
          exceptional = true;
        }
        final selected = p?.investment ?? terms.minimum;
        final text = Theme.of(context).textTheme;
        final tokens = ShehnatTokens.of(context);
        final presets = <BigInt>{
          terms.minimum,
          for (final dollars in [1000, 5000, 10000, 25000])
            if (BigInt.from(dollars * 100) >= terms.minimum &&
                BigInt.from(dollars * 100) <= terms.maximum)
              BigInt.from(dollars * 100),
          terms.maximum,
        }.toList()..sort();
        return Column(
          key: const Key('investment-calculator'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: ShehnatSpace.space2,
          children: [
            Material(
              color: tokens.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(ShehnatRadius.card),
                side: BorderSide(color: tokens.line),
              ),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: ShehnatSpace.space1,
                  children: [
                    Row(
                      spacing: ShehnatSpace.space1,
                      children: [
                        const InvestorHeroArt(
                          InvestorIllustration.calculator,
                          size: 44,
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 2,
                            children: [
                              ShehnatSectionHeader(title: copy.calculatorTitle),
                              Text(
                                copy.calculatorRange(
                                  _usd(terms.minimum),
                                  _usd(terms.maximum),
                                ),
                                style: text.bodySmall?.copyWith(
                                  color: tokens.inkMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    TextField(
                      key: const Key('calculator-amount'),
                      controller: _controller,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: copy.calculatorAmount,
                        prefixText: r'$ ',
                        suffixText: 'USD',
                        errorText:
                            state.amount.isNotEmpty && p == null && !exceptional
                            ? copy.calculatorRange(
                                _usd(terms.minimum),
                                _usd(terms.maximum),
                              )
                            : null,
                      ),
                      onChanged: cubit.changeAmount,
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final cents in presets)
                          ChoiceChip(
                            label: Text(_usd(cents)),
                            selected: p?.investment == cents,
                            onSelected: (_) => _select(cents),
                          ),
                      ],
                    ),
                    if (terms.minimum < terms.maximum)
                      Slider(
                        value: selected.toDouble(),
                        min: terms.minimum.toDouble(),
                        max: terms.maximum.toDouble(),
                        label: _usd(selected),
                        onChanged: (value) =>
                            _select(BigInt.from(value.round())),
                        semanticFormatterCallback: (value) =>
                            _usd(BigInt.from(value.round())),
                      ),
                  ],
                ),
              ),
            ),
            if (exceptional)
              ShehnatCallout(
                message: copy.calculatorExceptional,
                tone: ShehnatCalloutTone.attention,
              )
            else if (expected == null || loss == null)
              Material(
                color: tokens.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(ShehnatRadius.card),
                  side: BorderSide(color: tokens.line),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    copy.calculatorEnterAmount,
                    style: text.bodyMedium?.copyWith(color: tokens.inkMuted),
                  ),
                ),
              )
            else
              Material(
                color: tokens.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(ShehnatRadius.card),
                  side: BorderSide(color: tokens.line),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // The headline is always the expected trade; the loss case is
                    // beside it, and the switch only changes the working below.
                    ColoredBox(
                      color: tokens.surfaceSubtle,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 4,
                          children: [
                            Text(
                              copy.calculatorReturn,
                              style: text.labelMedium?.copyWith(
                                color: tokens.inkMuted,
                              ),
                            ),
                            Semantics(
                              container: true,
                              label:
                                  '${copy.calculatorReturn}: ${_usd(expected.payout)}',
                              child: ExcludeSemantics(
                                child: Text(
                                  _usd(expected.payout),
                                  key: const Key('calculator-return'),
                                  style: text.headlineMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: tokens.ink,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Text(
                              copy.calculatorCycle(
                                widget.detail.listing.cycleDays,
                              ),
                              style: text.bodySmall?.copyWith(
                                color: tokens.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Divider(height: 1, color: tokens.line),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: LayoutBuilder(
                        builder: (context, bounds) {
                          final exp = expected!;
                          final stacked =
                              bounds.maxWidth < 300 ||
                              MediaQuery.textScalerOf(context).scale(16) > 22;
                          final profit = Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 2,
                            children: [
                              Text(
                                copy.calculatorProfit,
                                style: text.labelMedium?.copyWith(
                                  color: tokens.inkMuted,
                                ),
                              ),
                              Text(
                                _usd(exp.yourResult),
                                key: const Key('calculator-profit'),
                                style: text.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: exp.yourResult.isNegative
                                      ? tokens.statusNegative
                                      : tokens.statusPositive,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          );
                          final roi = MergeSemantics(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 2,
                              children: [
                                Text(
                                  copy.calculatorRoi,
                                  style: text.labelMedium?.copyWith(
                                    color: tokens.inkMuted,
                                  ),
                                ),
                                Text(
                                  exp.roi,
                                  key: const Key('calculator-roi'),
                                  style: text.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                          if (stacked) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 12,
                              children: [profit, roi],
                            );
                          }
                          return Row(
                            children: [
                              Expanded(child: profit),
                              Container(
                                width: 1,
                                height: 38,
                                color: tokens.line,
                              ),
                              const SizedBox(width: 16),
                              Expanded(child: roi),
                            ],
                          );
                        },
                      ),
                    ),
                    Divider(height: 1, color: tokens.line),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: ShehnatMetricGroup(
                        inline: true,
                        items: [
                          for (final (label, result) in [
                            (copy.calculatorCompareExpected, expected.yourResult),
                            (copy.calculatorCompareLoss, loss.yourResult),
                          ])
                            ShehnatDisplayValue(
                              label,
                              _usd(result),
                              numeric: true,
                              metadata: copy.profitOrLossWord('$result'),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            Material(
              color: tokens.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(ShehnatRadius.card),
                side: BorderSide(color: tokens.line),
              ),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ExpansionTile(
                  key: const PageStorageKey('calculator-working'),
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: const EdgeInsets.only(bottom: 16),
                  expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                  title: Text(
                    copy.howItsWorkedOut,
                    style: text.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  children: [
                    Wrap(
                      spacing: 8,
                      children: [
                        ChoiceChip(
                          label: Text(copy.calculatorExpected),
                          selected: !state.lossScenario,
                          onSelected: (_) => cubit.changeScenario(false),
                        ),
                        ChoiceChip(
                          label: Text(copy.calculatorLoss),
                          selected: state.lossScenario,
                          onSelected: (_) => cubit.changeScenario(true),
                        ),
                      ],
                    ),
                    if (state.lossScenario)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          copy.calculatorLossNote,
                          style: text.bodySmall?.copyWith(
                            color: tokens.inkMuted,
                          ),
                        ),
                      ),
                    if (!exceptional && p != null) ...[
                      if (state.lossScenario)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: ShehnatMetricGroup(
                            inline: true,
                            items: [
                              ShehnatDisplayValue(
                                copy.calculatorReturn,
                                _usd(p.payout),
                                numeric: true,
                              ),
                              ShehnatDisplayValue(
                                copy.calculatorRoi,
                                p.roi,
                                numeric: true,
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: ShehnatSpace.space2),
                      _Breakdown(
                        title: copy.calculatorCapital,
                        chart: _AllocationBar(
                          parts: [
                            (terms.brokerCapital, tokens.signatureAccent),
                            (terms.treasuryCapital, tokens.lineStrong),
                            (p.otherCapital, tokens.surfaceSubtle),
                            (p.investment, tokens.primary),
                          ],
                        ),
                        rows: [
                          (copy.calculatorDeal, _usd(terms.target)),
                          (
                            copy.calculatorOffer,
                            '${formatMillionthsPercent(BigInt.from(1000000) - terms.poolMillionths)} : ${formatMillionthsPercent(terms.poolMillionths)}',
                          ),
                          (copy.calculatorBrokerCapital, _usd(terms.brokerCapital)),
                          if (terms.treasuryCapital > BigInt.zero)
                            (
                              copy.calculatorTreasuryCapital,
                              _usd(terms.treasuryCapital),
                            ),
                          (copy.calculatorOtherCapital, _usd(p.otherCapital)),
                          (copy.calculatorYourCapital, _usd(p.investment)),
                        ],
                      ),
                      _Breakdown(
                        title: copy.calculatorTrade,
                        rows: [
                          (
                            state.lossScenario
                                ? copy.calculatorScenarioSale
                                : copy.calculatorSale,
                            _usd(p.sale),
                          ),
                          (copy.calculatorCosts, _usd(-terms.target)),
                          (copy.calculatorGross, _usd(p.gross)),
                          (copy.calculatorFee, _usd(-p.fee)),
                          (copy.calculatorNet, _usd(p.net)),
                        ],
                      ),
                      _Breakdown(
                        title: copy.calculatorDistribution,
                        chart: _AllocationBar(
                          parts: [
                            (p.brokerMargin.abs(), tokens.signatureAccent),
                            (p.otherResult.abs(), tokens.surfaceSubtle),
                            (p.treasuryResult.abs(), tokens.lineStrong),
                            (p.yourResult.abs(), tokens.primary),
                          ],
                        ),
                        rows: [
                          (copy.calculatorManagement, _usd(p.management)),
                          (
                            copy.calculatorBrokerCapitalResult,
                            _usd(p.brokerCapitalResult),
                          ),
                          (copy.calculatorBrokerMargin, _usd(p.brokerMargin)),
                          (copy.calculatorOtherMargin, _usd(p.otherResult)),
                          if (terms.treasuryCapital > BigInt.zero) ...[
                            (
                              copy.calculatorTreasuryMargin,
                              _usd(p.treasuryResult),
                            ),
                            if (terms.shareholderBps != null) ...[
                              (copy.calculatorShareholder, _usd(p.shareholder)),
                              (copy.calculatorReserve, _usd(p.reserve)),
                              (
                                copy.calculatorTreasuryRetained,
                                _usd(p.treasuryRetained),
                              ),
                            ],
                          ],
                          (copy.calculatorYourMargin, _usd(p.yourResult)),
                        ],
                      ),
                      if (terms.shareholderBps != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            copy.calculatorShareholderNote,
                            style: text.bodySmall?.copyWith(
                              color: tokens.inkMuted,
                            ),
                          ),
                        ),
                    ],
                    const SizedBox(height: ShehnatSpace.space2),
                    Text(
                      copy.calculatorTermsVersion(widget.detail.ruleRevision),
                      style: text.bodySmall?.copyWith(color: tokens.inkMuted),
                    ),
                    Text(
                      copy.calculatorRuleNote,
                      style: text.bodySmall?.copyWith(color: tokens.inkMuted),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      copy.calculatorDisclaimer,
                      style: text.bodySmall?.copyWith(color: tokens.inkMuted),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      copy.calculatorNoBalancePromise,
                      style: text.bodySmall?.copyWith(color: tokens.inkMuted),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Breakdown extends StatelessWidget {
  const _Breakdown({required this.title, required this.rows, this.chart});
  final String title;
  final List<(String, String)> rows;
  final Widget? chart;

  @override
  Widget build(BuildContext context) {
    final t = ShehnatTokens.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: t.bg,
          borderRadius: BorderRadius.circular(ShehnatRadius.card),
          border: Border.all(color: t.line),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ShehnatSectionHeader(title: title),
              if (chart != null) ...[
                chart!,
                const SizedBox(height: 8),
              ],
              for (var i = 0; i < rows.length; i++) ...[
                if (i == rows.length - 1) Divider(color: t.line),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: Text(rows[i].$1)),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          rows[i].$2,
                          textAlign: TextAlign.end,
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                            fontWeight: i == rows.length - 1
                                ? FontWeight.w700
                                : FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _AllocationBar extends StatelessWidget {
  const _AllocationBar({required this.parts});
  final List<(BigInt, Color)> parts;

  @override
  Widget build(BuildContext context) {
    final total = parts.fold(BigInt.zero, (sum, part) => sum + part.$1);
    if (total == BigInt.zero) return const SizedBox.shrink();
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: SizedBox(
          height: 10,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (amount, color) in parts)
                if (amount > BigInt.zero)
                  Expanded(
                    // Visual proportions only; all monetary values are BigInt.
                    flex: ((amount * BigInt.from(10000)) ~/ total)
                        .toInt().clamp(1, 10000).toInt(),
                    child: ColoredBox(color: color),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
