import 'package:shehnat_investor/widgets/kyc_required.dart';
import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:shehnat_investor/widgets/investor_art_panel.dart';
import 'package:shehnat_investor/api/support_reference.dart';
import 'package:shehnat_investor/money.dart';

import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/wallet_statement/domain/statement_period.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart' show BlocBuilder;
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/participation/data.dart';

import 'bloc/wallet_statement_bloc.dart';
import 'bloc/wallet_statement_event.dart';
import 'bloc/wallet_statement_state.dart';
import 'statement_totals_panel.dart';

// Shareable widgets each live in a separately named part file.
part 'widget_parts/wallet_statement_view.dart';
part 'widget_parts/recent_wallet_activity_view.dart';

class _WalletStatementViewState extends State<WalletStatementView> {
  late final _from = TextEditingController(
    text: formatDateText(widget.bloc.state.period?.from ?? ''),
  );
  late final _through = TextEditingController(
    text: formatDateText(widget.bloc.state.period?.through ?? ''),
  );
  bool _invalidDates = false;
  bool _saving = false;
  String? _exportError;
  @override
  void dispose() {
    _from.dispose();
    _through.dispose();
    super.dispose();
  }

  void _filter(String? direction) {
    final from = isoFromTypedDate(_from.text),
        through = isoFromTypedDate(_through.text);
    final period = StatementPeriod.parse(from, through);
    final invalid = (from.isNotEmpty || through.isNotEmpty) && period == null;
    if (_invalidDates != invalid) setState(() => _invalidDates = invalid);
    if (invalid) return;
    widget.bloc.add(
      WalletStatementFilterChanged(direction: direction, period: period),
    );
  }

  Future<void> _download(String format) async {
    final export = widget.onExport;
    final current = widget.bloc.state;
    final period = current.period;
    if (export == null ||
        period == null ||
        !current.statementExportReady ||
        _saving) {
      return;
    }
    setState(() {
      _saving = true;
      _exportError = null;
    });
    try {
      final bytes = await export(period.from, period.through, format);
      if (!mounted) return;
      final name = 'wallet-statement-${period.from}-${period.through}.$format';
      final location = await getSaveLocation(suggestedName: name);
      if (location == null || !mounted) return;
      await XFile.fromData(
        Uint8List.fromList(bytes),
        mimeType: format == 'pdf' ? 'application/pdf' : 'text/csv',
        name: name,
      ).saveTo(location.path);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(
        () => _exportError = error.code == 'statement_too_large'
            ? InvestorStrings.of(context).thisPeriodIsTooLarge
            : InvestorStrings.of(context)
                  .theStatementFileIsNot(safeSupportReference(error)),
      );
    } catch (_) {
      if (!mounted) return;
      setState(
        () =>
            _exportError = InvestorStrings.of(context).statementFileUnavailable,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<WalletStatementBloc, WalletStatementState>(
    bloc: widget.bloc,
    builder: (context, state) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          type: MaterialType.transparency,
          child: ExpansionTile(
            title: Text(InvestorStrings.of(context).infoStatementFilters),
            initiallyExpanded: state.filtered || state.period != null,
            tilePadding: EdgeInsets.zero,
            shape: const Border(),
            collapsedShape: const Border(),
            childrenPadding: const EdgeInsets.only(top: ShehnatSpace.space1),
            expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButton<String>(
                key: const Key('wallet-direction-filter'),
                isExpanded: true,
                value: state.direction ?? '',
                items: [
                  DropdownMenuItem(
                    value: '',
                    child: Text(InvestorStrings.of(context).allDirections),
                  ),
                  DropdownMenuItem(
                    value: 'credit',
                    child: Text(InvestorStrings.of(context).postedCredits),
                  ),
                  DropdownMenuItem(
                    value: 'debit',
                    child: Text(InvestorStrings.of(context).postedDebits),
                  ),
                ],
                onChanged: (value) => _filter(value == '' ? null : value),
              ),
              const SizedBox(height: ShehnatSpace.space2),
              TextField(
                key: const Key('statement-from'),
                controller: _from,
                decoration: InputDecoration(
                  labelText: InvestorStrings.of(context).fromDay,
                  hintText: InvestorStrings.of(context).ddMmYyyy,
                ),
              ),
              const SizedBox(height: ShehnatSpace.space2),
              TextField(
                key: const Key('statement-through'),
                controller: _through,
                decoration: InputDecoration(
                  labelText: InvestorStrings.of(context).throughDay,
                  hintText: InvestorStrings.of(context).ddMmYyyy,
                  errorMaxLines: 4,
                  errorText: _invalidDates
                      ? InvestorStrings.of(context).invalidPeriod
                      : null,
                ),
                onSubmitted: (_) => _filter(state.direction),
              ),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                children: [
                  TextButton(
                    onPressed: () => _filter(state.direction),
                    child: Text(InvestorStrings.of(context).applyFilters),
                  ),
                  TextButton(
                    onPressed: () {
                      _from.clear();
                      _through.clear();
                      setState(() => _invalidDates = false);
                      widget.bloc.add(const WalletStatementFilterChanged());
                    },
                    child: Text(InvestorStrings.of(context).clearFilters),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: ShehnatSpace.space2),
        if (state.period case final period?)
          Text(
            InvestorStrings.of(context).appliedPeriod(
              formatDateText(period.from),
              formatDateText(period.through),
            ),
          ),
        if (state.totals case final totals?)
          StatementTotalsPanel(totals: totals)
        else if (state.period != null && !state.loading && state.error == null)
          ShehnatCallout(
            message: InvestorStrings.of(context).totalsUnavailable,
          ),
        if (widget.onExport != null && state.statementExportReady) ...[
          const SizedBox(height: ShehnatSpace.space2),
          ShehnatSectionHeader(
            title: InvestorStrings.of(context).infoStatementDownloads,
          ),
          ShehnatCallout(
            message: InvestorStrings.of(context).theFileIsTheServer,
          ),
          if (_exportError != null) InvestorNotice(message: _exportError!),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              ShehnatButton(
                label: InvestorStrings.of(context).downloadCsv,
                illustration: ShehnatArt.documents,
                variant: ShehnatButtonVariant.secondary,
                onPressed: _saving ? null : () => _download('csv'),
              ),
              ShehnatButton(
                label: InvestorStrings.of(context).downloadPdf,
                illustration: ShehnatArt.documents,
                variant: ShehnatButtonVariant.secondary,
                onPressed: _saving ? null : () => _download('pdf'),
              ),
            ],
          ),
        ],
        if (widget.onExport != null && state.statementExportBlocked)
          ShehnatCallout(
            message: InvestorStrings.of(context).loadTheRemainingJournalsBefore,
          ),
        if (state.loading) const InvestorLoading(showLabel: false),
        if (refusedForKyc(context, state.error))
          widget.quietForKyc ? const SizedBox.shrink() : const KycRequired()
        else if (state.error != null) ...[
          InvestorNotice(
            lead: InvestorStrings.of(context).unableToLoadStatement,
            message: participationError(state.error!),
            tone: ShehnatCalloutTone.error,
          ),
          ShehnatButton(
            label: InvestorStrings.of(context).retry,
            onPressed: () =>
                widget.bloc.add(const WalletStatementRefreshRequested()),
          ),
        ],
        if (!state.loading && state.error == null && state.items.isEmpty)
          ShehnatEmptyState(
            illustration: ShehnatArt.wallet,
            title: state.filtered
                ? InvestorStrings.of(context).noMatchingTransactions
                : InvestorStrings.of(context).noRecordedWalletActivity,
          ),
        if (state.items.isNotEmpty) const _StatementColumnHeader(),
        for (final item in state.items) _StatementRow(item: item),
        if (state.pageError != null)
          InvestorNotice(
            lead: InvestorStrings.of(context).unableToLoadOlderRecords,
            message: participationError(state.pageError!),
            tone: ShehnatCalloutTone.attention,
          ),
        if (state.loadingMore)
          const InvestorLoading(showLabel: false, more: true),
        if (state.nextCursor != null)
          ShehnatButton(
            label: state.pageError == null
                ? InvestorStrings.of(context).loadOlderTransactions
                : InvestorStrings.of(context).retryLoadingOlderTransactions,
            variant: ShehnatButtonVariant.secondary,
            onPressed: state.loadingMore
                ? null
                : () => widget.bloc.add(const WalletStatementMoreRequested()),
          ),
      ],
    ),
  );
}

class _PostedWalletRow extends StatelessWidget {
  const _PostedWalletRow({required this.item});

  final WalletTransaction item;

  @override
  Widget build(BuildContext context) => ShehnatMoneyRow(
    label: InvestorStrings.of(context).recordLabel(item.kind),
    amount: usdAmountFromCents(item.amountCents),
    currency: 'USD',
    asOf: formatInstantText(context, item.postedAt),
  );
}

/// Narrow screens and large text keep one column; a debit then reads from its
/// minus sign.
bool _twoAmountColumns(BuildContext context, BoxConstraints box) =>
    box.maxWidth >= 300 && MediaQuery.textScalerOf(context).scale(16) <= 22;

Widget _statementColumns(Widget entry, Widget credit, Widget debit) => Row(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Expanded(flex: 8, child: entry),
    const SizedBox(width: ShehnatSpace.space1),
    Expanded(flex: 5, child: credit),
    const SizedBox(width: ShehnatSpace.space1),
    Expanded(flex: 5, child: debit),
  ],
);

class _StatementColumnHeader extends StatelessWidget {
  const _StatementColumnHeader();

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final style = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: ShehnatTokens.of(context).inkMuted);
    Widget heading(String text) =>
        Text(text, style: style, textAlign: TextAlign.end);
    return LayoutBuilder(
      builder: (context, box) => _twoAmountColumns(context, box)
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: _statementColumns(
                const SizedBox.shrink(),
                heading(copy.postedCredits),
                heading(copy.postedDebits),
              ),
            )
          : const SizedBox.shrink(),
    );
  }
}

class _StatementRow extends StatelessWidget {
  const _StatementRow({required this.item});

  final WalletTransaction item;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      if (!_twoAmountColumns(context, box)) {
        return _PostedWalletRow(item: item);
      }
      final copy = InvestorStrings.of(context);
      final text = Theme.of(context).textTheme;
      final tokens = ShehnatTokens.of(context);
      final debit = item.amountCents.startsWith('-');
      final amount = usdFromCents(
        debit ? item.amountCents.substring(1) : item.amountCents,
      );
      Widget cell(bool used, String column) => used
          ? FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerEnd,
              child: Text(
                amount,
                semanticsLabel: '$column $amount',
                textDirection: TextDirection.ltr,
                style: text.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            )
          : const SizedBox.shrink();
      return MergeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: tokens.line)),
          ),
          child: _statementColumns(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(copy.recordLabel(item.kind), style: text.bodyLarge),
                Text(
                  formatInstantText(context, item.postedAt),
                  style: text.bodySmall?.copyWith(color: tokens.inkMuted),
                ),
              ],
            ),
            cell(!debit, copy.postedCredits),
            cell(debit, copy.postedDebits),
          ),
        ),
      );
    },
  );
}
