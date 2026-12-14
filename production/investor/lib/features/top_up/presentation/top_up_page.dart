import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:flutter_bloc/flutter_bloc.dart' show BlocProvider, BlocBuilder, ReadContext, WatchContext;
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/api/support_reference.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';

import '../data/top_up_history.dart';

class AddFundsPage extends StatelessWidget {
  const AddFundsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final auth=context.read<AuthBloc>();
    final access=context.read<AccessBloc>();
    final session=context.watch<AuthBloc>().state;
    final allowed=context.watch<AccessBloc>().state.canOpenWalletCommands;
    if(session is! AuthAuthenticated||!allowed||!auth.isCurrentSession(session.account)){
      return const ScaffoldPage(screenId:'WAL-02',title:'Add funds',
        purpose:'Verified investor access is required.');
    }
    final api=context.watch<InvestorApi>();
    final scope=context.read<FinancialScope>();
    bool current()=>auth.isCurrentSession(session.account)&&!access.isClosed&&
        access.state.canOpenWalletCommands&&!scope.isClosed;
    Future<TopUpHistory> load({String? before}) async {
      if(!current())throw const SessionRevoked();
      final page=TopUpHistory.fromJson(await api.topUpHistory(before:before));
      if(!current())throw const SessionRevoked();
      return page;
    }
    return KeyedSubtree(key:ObjectKey(session.account),child:
      BlocProvider<ReadBloc<TopUpHistory>>(
        key:ObjectKey(api),
        create:(_)=>ReadBloc<TopUpHistory>(()=>load(),loadMore:(page) async =>
          page.canLoadMore?page.append(await load(before:page.nextCursor)):page
        )..add(const ReadRequested()),
        child:_TopUpView(current:current,refreshWallet:(){
          if(current())scope.refreshWalletReads();
        }),
      ),
    );
  }
}

class _TopUpView extends StatelessWidget {
  const _TopUpView({required this.current,required this.refreshWallet});
  final bool Function() current;
  final VoidCallback refreshWallet;

  @override
  Widget build(BuildContext context) => ScaffoldPage(
    screenId: 'WAL-02',
    title: 'Add funds',
    purpose: 'Review recorded funding activity. This screen cannot initiate payments.',
    children: current() ? [
      const ShehnatCallout(
        lead: 'Payments not available',
        message: 'Payment initiation is not available here. Manual bank top-ups are recorded and independently verified by authorized staff. Do not send money using this screen or an unverified payment instruction.',
      ),
      const SizedBox(height: 16),
      const Text('Manual bank funding requires staff verification of a USD transfer from an account in your own name. Managing a bank account does not initiate a payment.'),
      const ShehnatCallout(message: 'A staff-recorded transfer may not appear here until it is approved. If a transfer is missing, refresh history and contact support with your existing transfer reference. Do not send another transfer to resolve missing history.'),
      ScreenButton(label: 'Manage bank accounts', onPressed: () {
        if (!current()) return;
        context.go('/profile/bank-accounts');
      }),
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
                    title: usdFromCents(item.amountCents),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Recorded request status: ${item.status}'),
                        Text(item.statusExplanation),
                        Text(item.createdAt),
                        if (item.expiresAt != null) Text('Expires: ${item.expiresAt}'),
                        SelectableText('Request: ${item.id}'),
                        if (item.creditJournalId != null)
                          SelectableText('Posted credit journal: ${item.creditJournalId}'),
                        if (item.reversalJournalId != null)
                          SelectableText('Posted reversal journal: ${item.reversalJournalId}'),
                      ],
                    ),
                  ),
                ),
              if(value.hasMore&&!value.canLoadMore)const Text('Showing the latest 50 requests only.'),
              if(pageError!=null)InvestorNotice(message:'Unable to load older payment requests. Retry or refresh.${safeSupportReference(pageError)}'),
              if(loadingMore)const InvestorLoading(showLabel:false,more:true),
              if(value.canLoadMore)ScreenButton(label:pageError==null?'Load older payment requests':'Retry older payment requests',
                onPressed:loadingMore?null:(){
                  if(!current())return;
                  context.read<ReadBloc<TopUpHistory>>().add(const ReadMoreRequested());
                }),
              const ShehnatCallout(message: 'Request status is not proof of external payment. Refer to the wallet ledger for posted balances.'),
            ],
          ),
        },
      ),
      const SizedBox(height: 16),
      ScreenButton(label: 'Refresh history', onPressed: () {
        if(!current())return;
        context.read<ReadBloc<TopUpHistory>>().add(const ReadRequested());
        refreshWallet();
      }),
      ScreenButton(label: 'Return to wallet', onPressed: () {
        if(!current())return;
        refreshWallet();
        context.go('/wallet');
      }),
    ] : const [],
  );
}
