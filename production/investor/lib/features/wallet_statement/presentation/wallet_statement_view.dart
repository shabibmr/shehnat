import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_investor/widgets/investor_financial.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart' show BlocBuilder;
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/participation/data.dart';

import 'bloc/wallet_statement_bloc.dart';
import 'bloc/wallet_statement_event.dart';
import 'bloc/wallet_statement_state.dart';

class WalletStatementView extends StatefulWidget {
  const WalletStatementView({super.key, required this.bloc});
  final WalletStatementBloc bloc;
  @override
  State<WalletStatementView> createState() => _WalletStatementViewState();
}

class _WalletStatementViewState extends State<WalletStatementView> {
  late final _kind = TextEditingController(text: widget.bloc.state.kind ?? '');
  @override
  void dispose() {
    _kind.dispose();
    super.dispose();
  }

  void _filter(String? direction) => widget.bloc.add(
    WalletStatementFilterChanged(kind: _kind.text, direction: direction));

  @override
  Widget build(BuildContext context) => BlocBuilder<WalletStatementBloc, WalletStatementState>(
    bloc: widget.bloc,
    builder: (context, state) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButton<String>(
          key: const Key('wallet-direction-filter'),
          isExpanded: true,
          value: state.direction ?? '',
          items: const [
            DropdownMenuItem(value: '', child: Text('All directions')),
            DropdownMenuItem(value: 'credit', child: Text('Credits')),
            DropdownMenuItem(value: 'debit', child: Text('Debits')),
          ],
          onChanged: (value) => _filter(value == '' ? null : value),
        ),
        TextField(
          key: const Key('wallet-kind-filter'),
          controller: _kind,
          maxLength: 100,
          decoration: const InputDecoration(
            labelText: 'Transaction type (exact ledger code)',
            helperText: 'Leave blank for all types.',
          ),
          onSubmitted: (_) => _filter(state.direction),
        ),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            TextButton(onPressed: () => _filter(state.direction), child: const Text('Apply filters')),
            TextButton(onPressed: () {
              _kind.clear();
              widget.bloc.add(const WalletStatementFilterChanged());
            }, child: const Text('Clear filters')),
          ],
        ),
        if (state.loading) const InvestorLoading(showLabel:false),
        if (state.error != null) ...[
          ShehnatCallout(lead: 'Unable to load statement', message: participationError(state.error!)),
          ShehnatButton(label: InvestorStrings.of(context).retry, onPressed: () => widget.bloc.add(const WalletStatementRefreshRequested())),
        ],
        if (!state.loading && state.error == null && state.items.isEmpty)
          ShehnatEmptyState(title: state.filtered ? 'No matching transactions' : 'No recorded wallet activity'),
        for (final item in state.items)
          InvestorLedgerRow(
            label: item.kind.replaceAll('_', ' '),
            cents: item.amountCents,
            currency: 'USD',
            asOf: item.postedAt,
            source: 'Ledger ${item.id}',
            timestampLabel:'Posted',
          ),
        if (state.pageError != null)
          ShehnatCallout(lead: 'Unable to load older records', message: participationError(state.pageError!)),
        if (state.loadingMore) const InvestorLoading(showLabel:false,more:true),
        if (state.nextCursor != null)
          ShehnatButton(
            label: state.pageError == null ? 'Load older transactions' : 'Retry loading older transactions',
            variant: ShehnatButtonVariant.secondary,
            onPressed: state.loadingMore ? null : () => widget.bloc.add(const WalletStatementMoreRequested()),
          ),
      ],
    ),
  );
}
