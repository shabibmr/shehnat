import 'package:flutter_bloc/flutter_bloc.dart'
    show BlocBuilder, ReadContext, WatchContext;
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/features/profile/presentation/reports/statement_header.dart';
import 'package:shehnat_investor/features/settings/presentation/investor_preferences_cubit.dart';
import 'package:shehnat_investor/features/wallet_statement/domain/statement_period.dart';
import 'package:shehnat_investor/features/wallet_statement/presentation/bloc/wallet_statement_bloc.dart';
import 'package:shehnat_investor/features/wallet_statement/presentation/bloc/wallet_statement_event.dart';
import 'package:shehnat_investor/features/wallet_statement/presentation/bloc/wallet_statement_state.dart';
import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/participation/journey_page.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_investor/widgets/kyc_required.dart';
import 'package:shehnat_investor/widgets/shared.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// Account statement under the Account tab: a period, its entries and the
/// current wallet balance.
class AccountStatementPage extends StatelessWidget {
  const AccountStatementPage({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = context.watch<FinancialScope>();
    // A new session starts a new statement.
    return _Statement(key: ObjectKey(scope), scope: scope);
  }
}

class _Statement extends StatefulWidget {
  const _Statement({super.key, required this.scope});
  final FinancialScope scope;

  @override
  State<_Statement> createState() => _StatementState();
}

class _StatementState extends State<_Statement> {
  late final WalletStatementBloc _bloc = widget.scope.newWalletStatement();
  PeriodDays _period = PeriodDays.monthToDate();
  String? _exportError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _bloc.close();
    super.dispose();
  }

  void _load() => _bloc.add(
    WalletStatementFilterChanged(
      period: StatementPeriod.parse(_period.fromIso, _period.toIso),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    return BlocBuilder<WalletStatementBloc, WalletStatementState>(
      bloc: _bloc,
      builder: (context, state) => JourneyPage(
        id: 'PROF-07',
        title: copy.screenTitle('PROF-07'),
        pullToRefresh: true,
        refresh: () {
          widget.scope.refreshWalletReads();
          _bloc.add(const WalletStatementRefreshRequested());
        },
        actions: [
          StatementExportMenu(
            filePrefix: 'wallet-statement',
            period: _period,
            // The file must match a table that is complete on screen.
            enabled: state.statementExportReady,
            onExport: (from, through, format) => context
                .read<InvestorApi>()
                .walletStatement(from: from, through: through, format: format),
            onError: (message) => setState(() => _exportError = message),
          ),
        ],
        pinned: PeriodBar(
          period: _period,
          onChanged: (period) {
            setState(() {
              _period = period;
              _exportError = null;
            });
            _load();
          },
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: ShehnatSpace.space2,
          children: refusedForKyc(context, state.error)
              ? const [KycRequired()]
              : [
                  if (_exportError != null)
                    InvestorNotice(message: _exportError!),
                  if (state.loading) const InvestorLoading(showLabel: false),
                  if (state.error != null) ...[
                    InvestorNotice(
                      lead: copy.unableToLoadStatement,
                      message: participationError(state.error!),
                      tone: ShehnatCalloutTone.error,
                    ),
                    ShehnatButton(label: copy.retry, onPressed: _load),
                  ],
                  if (state.items.isNotEmpty) _StatementTable(state.items),
                  if (!state.loading &&
                      state.error == null &&
                      state.items.isEmpty)
                    ShehnatEmptyState(
                      illustration: ShehnatArt.wallet,
                      title: copy.noMatchingTransactions,
                    ),
                  if (state.pageError != null)
                    InvestorNotice(
                      lead: copy.unableToLoadOlderRecords,
                      message: participationError(state.pageError!),
                      tone: ShehnatCalloutTone.attention,
                    ),
                  if (state.loadingMore)
                    const InvestorLoading(showLabel: false, more: true),
                  if (state.nextCursor != null) ...[
                    if (state.statementExportBlocked)
                      ShehnatCallout(
                        message: copy.loadTheRemainingJournalsBefore,
                      ),
                    ShehnatButton(
                      label: state.pageError == null
                          ? copy.loadOlderTransactions
                          : copy.retryLoadingOlderTransactions,
                      variant: ShehnatButtonVariant.secondary,
                      onPressed: state.loadingMore
                          ? null
                          : () =>
                                _bloc.add(const WalletStatementMoreRequested()),
                    ),
                  ],
                  _Totals(
                    widget.scope,
                    // A part-loaded period would understate the totals.
                    entries:
                        !state.loading &&
                            state.error == null &&
                            state.nextCursor == null
                        ? state.items
                        : null,
                  ),
                ],
        ),
      ),
    );
  }
}

class _StatementTable extends StatelessWidget {
  const _StatementTable(this.items);
  final List<WalletTransaction> items;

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
    Widget whole(String value, {bool end = false}) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: end
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: cell(value, end: end),
    );

    return Table(
      columnWidths: const {
        0: FlexColumnWidth(6),
        1: FlexColumnWidth(7),
        2: FlexColumnWidth(5),
        3: FlexColumnWidth(5),
      },
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      border: TableBorder(
        horizontalInside: BorderSide(color: tokens.line),
        bottom: BorderSide(color: tokens.line),
      ),
      children: [
        TableRow(
          children: [
            cell(copy.statementDate, style: heading),
            cell(copy.statementDescription, style: heading),
            cell(copy.postedCredits, style: heading, end: true),
            cell(copy.postedDebits, style: heading, end: true),
          ],
        ),
        for (final item in items) _row(copy, item, cell, whole),
      ],
    );
  }

  TableRow _row(
    InvestorStrings copy,
    WalletTransaction item,
    Widget Function(String) cell,
    Widget Function(String, {bool end}) whole,
  ) {
    final debit = item.amountCents.startsWith('-');
    final amount = usdFromCents(
      debit ? item.amountCents.substring(1) : item.amountCents,
    );
    // The UTC day, the same one the period selects by.
    final posted = item.postedAt.split('T').first;
    return TableRow(
      key: ValueKey(item.id),
      children: [
        whole(formatDateText(posted)),
        cell(copy.recordLabel(item.kind)),
        whole(debit ? '' : amount, end: true),
        whole(debit ? amount : '', end: true),
      ],
    );
  }
}

/// What the period added and withdrew, then the wallet balance now.
class _Totals extends StatelessWidget {
  const _Totals(this.scope, {required this.entries});
  final FinancialScope scope;

  /// Every entry of the period; null while they are not all loaded.
  final List<WalletTransaction>? entries;

  String? _sum(Set<String> kinds) => entries
      ?.where((entry) => kinds.contains(entry.kind))
      .fold(
        BigInt.zero,
        (sum, entry) => sum + BigInt.parse(entry.amountCents),
      )
      .abs()
      .toString();

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final hidden =
        context
            .watch<InvestorPreferencesCubit?>()
            ?.state
            .hideBalanceByDefault ??
        false;
    // Reversed top-ups and released withdrawals net off.
    final added = _sum(const {
      'wallet_topup',
      'wallet_top_up',
      'wallet_topup_reversal',
    });
    final withdrawn = _sum(const {'withdrawal_hold', 'withdrawal_release'});
    DetailKpiTile tile(String label, String? cents) => DetailKpiTile(
      label,
      hidden
          ? '••••••'
          : cents == null
          ? '—'
          : usdFromCents(cents),
      side: AlignmentDirectional.centerEnd,
      shrinkValue: true,
    );
    return BlocBuilder<ReadBloc<WalletSnapshot>, ReadState<WalletSnapshot>>(
      bloc: scope.wallet,
      builder: (context, state) {
        final tiles = [
          tile(copy.totalAdded, added),
          tile(copy.totalWithdrawn, withdrawn),
          tile(copy.availableWalletBalance, switch (state) {
            ReadReady(:final value) => value.walletBalanceCents,
            _ => null,
          }),
        ];
        // Very large text gets a tile to a line.
        if (MediaQuery.textScalerOf(context).scale(16) > 22) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: ShehnatSpace.space2,
            children: tiles,
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: ShehnatSpace.space1,
            children: [for (final t in tiles) Expanded(child: t)],
          ),
        );
      },
    );
  }
}
