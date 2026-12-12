import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_investor/widgets/investor_financial.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:flutter_bloc/flutter_bloc.dart' show BlocProvider, BlocBuilder, ReadContext, WatchContext;
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';

import '../data/top_up_history.dart';

class AddFundsPage extends StatelessWidget {
  const AddFundsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final api = context.watch<InvestorApi>();
    return BlocProvider<ReadBloc<TopUpHistory>>(
      key: ObjectKey(api),
      create: (_) => ReadBloc<TopUpHistory>(
        () async => TopUpHistory.fromJson(await api.topUpHistory()),
        loadMore:(page) async=>page.canLoadMore? page.append(await api.topUpHistory(offset:page.nextOffset).then(TopUpHistory.fromJson)):page,
      )..add(const ReadRequested()),
      child: const _TopUpView(),
    );
  }
}

class _TopUpView extends StatelessWidget {
  const _TopUpView();

  @override
  Widget build(BuildContext context) => ScaffoldPage(
    screenId: 'WAL-02',
    title: InvestorStrings.of(context).addFunds,
    purpose: 'Wallet funding is currently unavailable.',
    children: [
      const ShehnatCallout(
        lead: 'Payments not available',
        message: 'No approved payment mechanism is connected. Do not send money using this screen or an unverified payment instruction.',
      ),
      const SizedBox(height: 16),
      const Text('Payment request history'),
      const SizedBox(height: 12),
      BlocBuilder<ReadBloc<TopUpHistory>, ReadState<TopUpHistory>>(
        builder: (context, state) => switch (state) {
          ReadLoading<TopUpHistory>() => const InvestorLoading(showLabel:false),
          ReadFailed<TopUpHistory>(:final error) => InvestorNotice(message:'Unable to load payment history. No payment was initiated.${safeSupportReference(error)}'),
          ReadReady<TopUpHistory>(:final value,:final loadingMore,:final pageError) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (value.items.isEmpty) const ShehnatEmptyState(title: 'No payment requests'),
              for (final item in value.items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: ShehnatPanel(
                    title: 'Payment request',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        InvestorLedgerRow(label:'Requested amount',cents:item.amountCents,currency:item.currency,asOf:item.createdAt,source:'Payment request',timestampLabel:'Created'),
                        Text('Recorded request status: ${item.status}'),
                        Text(item.createdAt),
                        if (item.expiresAt != null) Text('Expires: ${item.expiresAt}'),
                        SelectableText('Request: ${item.id}'),
                      ],
                    ),
                  ),
                ),
              if(value.hasMore&&!value.canLoadMore)const Text('Showing the latest 50 requests only.'),
              if(pageError!=null)ShehnatCallout(message:'Unable to load older payment requests. Retry or refresh.${safeSupportReference(pageError)}'),
              if(loadingMore)const InvestorLoading(showLabel:false,more:true),
              if(value.canLoadMore)ScreenButton(label:'Load older payment requests',onPressed:loadingMore?null:()=>
                context.read<ReadBloc<TopUpHistory>>().add(const ReadMoreRequested())),
              const ShehnatCallout(message: 'Request status is not proof of external payment. Refer to the wallet ledger for posted balances.'),
            ],
          ),
        },
      ),
      const SizedBox(height: 16),
      ScreenButton(label: 'Refresh history', onPressed: () =>
        context.read<ReadBloc<TopUpHistory>>().add(const ReadRequested())),
      ScreenButton(label: InvestorStrings.of(context).returnToWallet, onPressed: () => context.go('/wallet')),
    ],
  );
}
