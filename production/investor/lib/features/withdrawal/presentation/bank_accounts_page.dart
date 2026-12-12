import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import 'package:shehnat_investor/router/screens.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import '../data/withdrawal_data.dart';

/// Read-only eligible beneficiaries. This is not a full bank register or a
/// verification service: each request returns a bounded keyset page.
class BankAccountsPage extends StatelessWidget {
  const BankAccountsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final auth=context.read<AuthBloc>();
    final access=context.read<AccessBloc>();
    final session=context.watch<AuthBloc>().state;
    final allowed=context.watch<AccessBloc>().state.canOpenWalletCommands;
    final screen=screenById('WAL-04');
    if(session is! AuthAuthenticated||!allowed||!auth.isCurrentSession(session.account)){
      return ScaffoldPage(screenId:screen.id,title:screen.title,
        purpose:'Verified investor access is required.');
    }
    final api=context.watch<InvestorApi>();
    bool current()=>auth.isCurrentSession(session.account)&&!access.isClosed&&access.state.canOpenWalletCommands;
    return KeyedSubtree(
      key:ObjectKey(session.account),
      child:BlocProvider<ReadBloc<WithdrawalOptions>>(
        key:ObjectKey(api),
        create:(_)=>ReadBloc<WithdrawalOptions>(() async {
          if(!current())throw StateError('Access changed');
          final options=WithdrawalOptions.fromJson(await api.withdrawalOptions());
          if(!current())throw StateError('Access changed');
          return options;
        },loadMore:(previous) async {
          if(!current()||previous.nextBankCursor==null)throw StateError('Access changed');
          final page=WithdrawalOptions.fromJson(await api.withdrawalOptions(after:previous.nextBankCursor));
          if(!current())throw StateError('Access changed');
          return previous.append(page);
        })..add(const ReadRequested()),
        child:BlocBuilder<ReadBloc<WithdrawalOptions>,ReadState<WithdrawalOptions>>(
          builder:(context,state)=>ScaffoldPage(
            screenId:screen.id,title:screen.title,purpose:screen.purpose,
            children:current()?[
              const Text('Only active verified accounts currently eligible for withdrawal are shown. This is not your complete bank account register.'),
              const Text('Adding, editing and verifying bank accounts is not available here.'),
              switch(state){
                ReadLoading<WithdrawalOptions>()=>const InvestorLoading(showLabel:false),
                ReadFailed<WithdrawalOptions>()=>const InvestorNotice(message:'Unable to load verified bank accounts. Refresh or sign in again.'),
                ReadReady<WithdrawalOptions>(:final value,:final loadingMore,:final pageError)=>Column(
                  crossAxisAlignment:CrossAxisAlignment.stretch,children:[
                    if(value.banks.isEmpty)const Text('No eligible verified bank accounts.'),
                    for(final bank in value.banks)
                      ListTile(
                        title:Text(bank.name),
                        subtitle:Text(bank.lastFour==null?'Account suffix unavailable':'•••• ${bank.lastFour}'),
                        trailing:bank.isDefault==true?const Text('Default'):null,
                      ),
                    if(pageError!=null)const InvestorNotice(message:'Unable to load more banks. Retry or refresh.'),
                    if(loadingMore)const InvestorLoading(showLabel:false),
                    if(value.hasMoreBanks)ScreenButton(label:'Load more verified banks',onPressed:loadingMore?null:()=>context.read<ReadBloc<WithdrawalOptions>>().add(const ReadMoreRequested())),
                  ],
                ),
              },
              ScreenButton(label:'Refresh bank accounts',onPressed:state is ReadLoading<WithdrawalOptions>?null:()=>context.read<ReadBloc<WithdrawalOptions>>().add(const ReadRequested())),
            ]:const [],
          ),
        ),
      ),
    );
  }
}
