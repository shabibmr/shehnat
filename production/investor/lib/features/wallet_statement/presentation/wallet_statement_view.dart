import 'package:shehnat_investor/features/wallet_statement/domain/statement_period.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart' show BlocBuilder;
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/widgets/investor_financial.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/participation/data.dart';

import 'bloc/wallet_statement_bloc.dart';
import 'bloc/wallet_statement_event.dart';
import 'bloc/wallet_statement_state.dart';
import 'statement_totals_panel.dart';

class WalletStatementView extends StatefulWidget {
  const WalletStatementView({super.key, required this.bloc});
  final WalletStatementBloc bloc;
  @override
  State<WalletStatementView> createState() => _WalletStatementViewState();
}

class _WalletStatementViewState extends State<WalletStatementView> {
  late final _from = TextEditingController(text:widget.bloc.state.period?.from);
  late final _through = TextEditingController(text:widget.bloc.state.period?.through);
  bool _invalidDates=false;
  late final _kind = TextEditingController(text: widget.bloc.state.kind ?? '');
  @override
  void dispose() {
    _from.dispose();
    _through.dispose();
    _kind.dispose();
    super.dispose();
  }

  void _filter(String? direction) {
    final from = _from.text.trim(), through = _through.text.trim();
    final period = StatementPeriod.parse(from,through);
    final invalid = (from.isNotEmpty || through.isNotEmpty) && period == null;
    if (_invalidDates != invalid) setState(() => _invalidDates = invalid);
    if (invalid) return;
    widget.bloc.add(WalletStatementFilterChanged(kind:_kind.text,direction:direction,period:period));
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<WalletStatementBloc, WalletStatementState>(
    bloc: widget.bloc,
    builder: (context, state) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: InvestorStrings.of(context).transactionDirection,
          child: DropdownButton<String>(
          key: const Key('wallet-direction-filter'),
          isExpanded: true,
          value: state.direction ?? '',
          items: [
            DropdownMenuItem(value: '', child: Text(InvestorStrings.of(context).allDirections)),
            DropdownMenuItem(value: 'credit', child: Text(InvestorStrings.of(context).postedCredits)),
            DropdownMenuItem(value: 'debit', child: Text(InvestorStrings.of(context).postedDebits)),
          ],
          onChanged: (value) => _filter(value == '' ? null : value),
          ),
        ),
        TextField(
          key: const Key('wallet-kind-filter'),
          controller: _kind,
          maxLength: 100,
          decoration: InputDecoration(
            labelText: InvestorStrings.of(context).transactionType,
            helperText: InvestorStrings.of(context).allTransactionTypesHint,
          ),
          onSubmitted: (_) => _filter(state.direction),
        ),
        TextField(
          key: const Key('statement-from'),
          controller: _from,
          decoration: InputDecoration(labelText: InvestorStrings.of(context).fromDay, hintText:'YYYY-MM-DD'),
        ),
        TextField(
          key: const Key('statement-through'),
          controller: _through,
          decoration: InputDecoration(labelText: InvestorStrings.of(context).throughDay, hintText:'YYYY-MM-DD',
            errorMaxLines: 4, errorText:_invalidDates ? InvestorStrings.of(context).invalidPeriod : null),
          onSubmitted: (_) => _filter(state.direction),
        ),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            TextButton(onPressed: () => _filter(state.direction), child: Text(InvestorStrings.of(context).applyFilters)),
            TextButton(onPressed: () {
              _kind.clear();
              _from.clear();
              _through.clear();
              setState(() => _invalidDates = false);
              widget.bloc.add(const WalletStatementFilterChanged());
            }, child: Text(InvestorStrings.of(context).clearFilters)),
          ],
        ),
        Semantics(
          liveRegion: true,
          child: Text(InvestorStrings.of(context).appliedStatementFilters(
            switch (state.direction) {
              'credit' => InvestorStrings.of(context).postedCredits,
              'debit' => InvestorStrings.of(context).postedDebits,
              _ => InvestorStrings.of(context).allDirections,
            }, state.kind),
            key: const Key('statement-applied-filters')),
        ),
        if (state.period case final period?)
          Text(InvestorStrings.of(context).appliedPeriod(period.from,period.through))
        else
          Text(InvestorStrings.of(context).allStatementDates),
        Text(InvestorStrings.of(context).statementOrder),
        if (state.totals case final totals?)
          StatementTotalsPanel(totals: totals)
        else if (state.period != null && !state.loading && state.error == null)
          ShehnatCallout(message: InvestorStrings.of(context).totalsUnavailable),
        if (state.loading) const InvestorLoading(showLabel:false),
        if (state.error != null) ...[
          InvestorNotice(lead: InvestorStrings.of(context).statementLoadFailed, message: participationError(state.error!)),
          ShehnatButton(label: InvestorStrings.of(context).retry, onPressed: () => widget.bloc.add(const WalletStatementRefreshRequested())),
        ],
        if (!state.loading && state.error == null && state.items.isEmpty)
          ShehnatEmptyState(title: state.filtered ? InvestorStrings.of(context).noMatchingTransactions : InvestorStrings.of(context).noWalletActivity),
        for (final item in state.items) ...[
          _PostedWalletRow(item: item),
          _JournalDetails(key: ObjectKey(item), item: item),
        ],
        if (state.pageError != null)
          InvestorNotice(lead: InvestorStrings.of(context).olderTransactionsFailed, message: participationError(state.pageError!)),
        if (state.loadingMore) const InvestorLoading(showLabel:false,more:true),
        if (state.nextCursor != null)
          ShehnatButton(
            label: state.pageError == null ? InvestorStrings.of(context).loadOlderTransactions : InvestorStrings.of(context).retryOlderTransactions,
            variant: ShehnatButtonVariant.secondary,
            onPressed: state.loadingMore ? null : () => widget.bloc.add(const WalletStatementMoreRequested()),
          ),
      ],
    ),
  );
}


class RecentWalletActivityView extends StatelessWidget {
  const RecentWalletActivityView({
    super.key,
    required this.bloc,
    required this.onViewStatement,
  });

  final WalletStatementBloc bloc;
  final VoidCallback onViewStatement;

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<WalletStatementBloc, WalletStatementState>(
        bloc: bloc,
        builder: (context, state) => ShehnatPanel(
          title: InvestorStrings.of(context).recentWalletActivity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (state.loading)
                const InvestorLoading(showLabel: false)
              else if (state.error case final error?) ...[
                InvestorNotice(
                  lead: InvestorStrings.of(context).walletActivityFailed,
                  message: participationError(error),
                ),
                ShehnatButton(
                  label: InvestorStrings.of(context).retryWalletActivity,
                  onPressed: () => bloc.add(const WalletStatementRefreshRequested()),
                ),
              ] else if (state.items.isEmpty)
                ShehnatEmptyState(title: InvestorStrings.of(context).noWalletActivity)
              else
                for (final item in state.items) _PostedWalletRow(item: item),
              ShehnatButton(
                label: InvestorStrings.of(context).viewWalletStatement,
                variant: ShehnatButtonVariant.secondary,
                onPressed: onViewStatement,
              ),
            ],
          ),
        ),
      );
}

class _PostedWalletRow extends StatelessWidget {
  const _PostedWalletRow({required this.item});

  final WalletTransaction item;

  @override
  Widget build(BuildContext context) => InvestorLedgerRow(
    label: item.kind.replaceAll('_', ' '),
    cents: item.amountCents,
    timestampLabel: InvestorStrings.of(context).posted,
    currency: 'USD',
    asOf: item.postedAt,
    source: InvestorStrings.of(context).ledgerReference(item.id),
  );
}

/// Remains in the statement subtree so a reset or denial removes details too.
class _JournalDetails extends StatelessWidget {
  const _JournalDetails({super.key, required this.item});
  final WalletTransaction item;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    return ExpansionTile(
      title: Text(copy.journalDetails),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(copy.journalDirection(BigInt.parse(item.amountCents).sign)),
        Text(copy.journalCode(item.kind)),
        Text(copy.journalTime(item.postedAt)),
        SelectableText(copy.journalReference(item.id)),
        Text(copy.journalScope, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
