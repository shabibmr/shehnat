import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/features/participation/domain/investment_projection.dart';
import 'package:shehnat_investor/features/participation/presentation/bloc/investment_calculator_cubit.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/participation/data.dart';

String _usd(BigInt cents) => usdFromCents(cents.toString());
String _compactPresetUsd(BigInt cents) {
  final thousandCents = BigInt.from(100000);
  if (cents >= thousandCents && cents % thousandCents == BigInt.zero) {
    return '\$${cents ~/ thousandCents}k';
  }
  return _usd(cents);
}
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
        final text = Theme.of(context).textTheme;
        final tokens = ShehnatTokens.of(context);
        final presetAmounts = <BigInt>[
          terms.minimum,
          for (final dollars in [5000, 10000, 25000])
            if (BigInt.from(dollars * 100) > terms.minimum &&
                BigInt.from(dollars * 100) < terms.maximum)
              BigInt.from(dollars * 100),
          if (terms.maximum > terms.minimum) terms.maximum,
        ];
        final presets = <(String, BigInt)>[
          for (final cents in presetAmounts)
            (
              cents == terms.minimum
                  ? copy.calculatorPresetMin
                  : cents == terms.maximum
                  ? copy.calculatorPresetMax
                  : _compactPresetUsd(cents),
              cents,
            ),
        ];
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
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 10,
                  children: [
                    LayoutBuilder(
                      builder: (context, bounds) {
                        final stacked =
                            bounds.maxWidth < 260 ||
                            MediaQuery.textScalerOf(context).scale(16) > 22;
                        final title = Semantics(
                          header: true,
                          child: Text(
                            copy.calculatorYourCapital,
                            style: text.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        );
                        final range = Text(
                          copy.calculatorShortRange(
                            _usd(terms.minimum),
                            _usd(terms.maximum),
                          ),
                          textDirection: TextDirection.ltr,
                          style: text.bodySmall?.copyWith(
                            color: tokens.inkMuted,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        );
                        if (stacked) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 2,
                            children: [title, range],
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          spacing: 8,
                          children: [
                            Expanded(child: title),
                            range,
                          ],
                        );
                      },
                    ),
                    TextField(
                      key: const Key('calculator-amount'),
                      controller: _controller,
                      textAlign: TextAlign.end,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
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
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        for (final (label, cents) in presets)
                          ChoiceChip(
                            label: Text(label),
                            selected: p?.investment == cents,
                            onSelected: (_) => _select(cents),
                          ),
                      ],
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
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  // Unified outcome card without nested borders or downside stress.
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 12,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 4,
                        children: [
                          Text(
                            copy.calculatorReturn,
                            style: text.labelMedium?.copyWith(
                              color: tokens.inkMuted,
                            ),
                          ),
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              Text(
                                _usd(expected.payout),
                                key: const Key('calculator-return'),
                                textDirection: TextDirection.ltr,
                                style: text.headlineMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: tokens.ink,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  color: tokens.surfaceSubtle,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    spacing: 4,
                                    children: [
                                      Text(
                                        expected.roi,
                                        key: const Key('calculator-roi'),
                                        textDirection: TextDirection.ltr,
                                        style: text.labelMedium?.copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: expected.yourResult.isNegative
                                              ? tokens.statusNegative
                                              : tokens.statusPositive,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        copy.calculatorRoiSuffix,
                                        style: text.labelMedium?.copyWith(
                                          fontWeight: FontWeight.w600,
                                          color: expected.yourResult.isNegative
                                              ? tokens.statusNegative
                                              : tokens.statusPositive,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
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
                      Divider(height: 1, color: tokens.line),
                      _ProfitRow(
                        label: copy.calculatorProfit,
                        amount: expected.yourResult,
                      ),
                    ],
                  ),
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
                          padding: const EdgeInsets.only(top: 10),
                          child: _KpiGrid([
                            _KpiTile(copy.calculatorReturn, _usd(p.payout)),
                            _KpiTile(copy.calculatorRoi, p.roi),
                          ]),
                        ),
                      const SizedBox(height: ShehnatSpace.space2),
                      _Breakdown(
                        title: copy.calculatorCapitalV2,
                        meta: copy.calculatorTargetMeta(_usd(terms.target)),
                        rows: [
                          if (terms.brokerCapital > BigInt.zero)
                            (
                              copy.calculatorBrokerCapital,
                              _usd(terms.brokerCapital),
                            ),
                          if (terms.treasuryCapital > BigInt.zero)
                            (
                              copy.calculatorTreasuryCapital,
                              _usd(terms.treasuryCapital),
                            ),
                          (copy.calculatorOtherInvestors, _usd(p.otherCapital)),
                          (copy.calculatorYourCapital, _usd(p.investment)),
                        ],
                      ),
                      _Breakdown(
                        title: copy.calculatorTradeV2,
                        rows: [
                          (
                            state.lossScenario
                                ? copy.calculatorScenarioSale
                                : copy.calculatorSale,
                            _usd(p.sale),
                          ),
                          (copy.calculatorDealCosts, _usd(-terms.target)),
                          (copy.calculatorServiceFeeShort, _usd(-p.fee)),
                          (copy.calculatorNetDistributable, _usd(p.net)),
                        ],
                      ),
                      _Breakdown(
                        title: copy.calculatorDistributionV2,
                        meta: copy.calculatorSplitMeta(
                          formatMillionthsPercent(
                            BigInt.from(1000000) - terms.poolMillionths,
                          ),
                          formatMillionthsPercent(terms.poolMillionths),
                        ),
                        rows: [
                          (copy.calculatorBrokerTotalShare, _usd(p.brokerMargin)),
                          (copy.calculatorOtherInvestors, _usd(p.otherResult)),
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
                          (copy.calculatorYourProfitLoss, _usd(p.yourResult)),
                        ],
                      ),
                      if (terms.shareholderBps != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            copy.calculatorShareholderNote,
                            style: text.bodySmall?.copyWith(
                              color: tokens.inkMuted,
                            ),
                          ),
                        ),
                    ],
                    const SizedBox(height: ShehnatSpace.space1),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: tokens.surfaceSubtle,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 6,
                          children: [
                            Text(
                              copy.calculatorRuleNote,
                              style: text.bodySmall?.copyWith(
                                color: tokens.inkMuted,
                              ),
                            ),
                            Text(
                              copy.calculatorDisclaimer,
                              style: text.bodySmall?.copyWith(
                                color: tokens.inkMuted,
                              ),
                            ),
                            Text(
                              copy.calculatorNoBalancePromise,
                              style: text.bodySmall?.copyWith(
                                color: tokens.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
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
  const _Breakdown({required this.title, required this.rows, this.meta});
  final String title;
  final String? meta;
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final t = ShehnatTokens.of(context);
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: ShehnatSpace.space2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: LayoutBuilder(
              builder: (context, bounds) {
                final stacked =
                    bounds.maxWidth < 260 ||
                    MediaQuery.textScalerOf(context).scale(16) > 22;
                final heading = Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: text.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: t.ink,
                    ),
                  ),
                );
                if (meta == null) return heading;
                final metaText = Text(
                  meta!,
                  style: text.bodySmall?.copyWith(
                    color: t.inkMuted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                );
                if (stacked) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [heading, metaText],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  spacing: 8,
                  children: [
                    Expanded(child: heading),
                    metaText,
                  ],
                );
              },
            ),
          ),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 1, color: t.line.withValues(alpha: 0.5)),
            _LedgerRow(
              rows[i].$1,
              rows[i].$2,
              strong: i == rows.length - 1,
            ),
          ],
        ],
      ),
    );
  }
}

/// Clean single-line ledger row; stacks label above value on narrow screens
/// or enlarged text scales so figures never wrap awkwardly or clip.
class _LedgerRow extends StatelessWidget {
  const _LedgerRow(this.label, this.value, {this.strong = false});
  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final t = ShehnatTokens.of(context);
    final text = Theme.of(context).textTheme;
    final labelStyle = strong
        ? text.bodySmall?.copyWith(color: t.ink, fontWeight: FontWeight.w600)
        : text.bodySmall?.copyWith(color: t.inkMuted);
    final valueStyle = (strong ? text.titleSmall : text.bodyMedium)?.copyWith(
      color: t.ink,
      fontWeight: strong ? FontWeight.w700 : FontWeight.w600,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: LayoutBuilder(
          builder: (context, bounds) {
            final stacked =
                bounds.maxWidth < 280 ||
                MediaQuery.textScalerOf(context).scale(16) > 22;
            if (stacked) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(label, style: labelStyle),
                  Text(
                    value,
                    textDirection: TextDirection.ltr,
                    style: valueStyle,
                  ),
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              spacing: ShehnatSpace.space1,
              children: [
                Expanded(child: Text(label, style: labelStyle)),
                Text(
                  value,
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.end,
                  style: valueStyle,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Overview-style bordered KPI tiles in two columns; one column when narrow
/// or under enlarged text scales.
class _KpiGrid extends StatelessWidget {
  const _KpiGrid(this.tiles);
  final List<_KpiTile> tiles;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, bounds) {
        final columns =
            bounds.maxWidth < 280 ||
                MediaQuery.textScalerOf(context).scale(16) > 22
            ? 1
            : 2;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            for (var i = 0; i < tiles.length; i += columns)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 10,
                  children: [
                    for (final tile in tiles.skip(i).take(columns))
                      Expanded(child: tile),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = ShehnatTokens.of(context);
    final text = Theme.of(context).textTheme;
    return MergeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: t.line),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            spacing: 6,
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  label,
                  style: text.labelMedium?.copyWith(color: t.inkMuted),
                ),
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  textDirection: TextDirection.ltr,
                  style: text.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: t.ink,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfitRow extends StatelessWidget {
  const _ProfitRow({required this.label, required this.amount});
  final String label;
  final BigInt amount;

  @override
  Widget build(BuildContext context) {
    final tokens = ShehnatTokens.of(context);
    final text = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, bounds) {
        final stacked =
            bounds.maxWidth < 260 ||
            MediaQuery.textScalerOf(context).scale(16) > 22;
        final labelText = Text(
          label,
          style: text.bodyMedium?.copyWith(color: tokens.inkMuted),
        );
        final valueText = Text(
          _usd(amount),
          key: const Key('calculator-profit'),
          textDirection: TextDirection.ltr,
          style: text.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: amount.isNegative
                ? tokens.statusNegative
                : tokens.statusPositive,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        );
        if (stacked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [labelText, valueText],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          spacing: 8,
          children: [
            Expanded(child: labelText),
            valueText,
          ],
        );
      },
    );
  }
}
