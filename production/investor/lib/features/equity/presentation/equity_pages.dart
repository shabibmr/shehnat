import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart' show BlocProvider,BlocBuilder,BlocListener,ReadContext,WatchContext,Cubit;
import 'package:go_router/go_router.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_event.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';
import '../data/equity_statement.dart';

class EquityPage extends StatelessWidget {
  const EquityPage({super.key});
  @override
  Widget build(BuildContext context){
    final auth=context.watch<AuthBloc>();
    final session=auth.state;
    if(session is! AuthAuthenticated||!auth.isCurrentSession(session.account)||!context.watch<AccessBloc>().state.canAccessEquity)return const ScaffoldPage(screenId:'EQ-01',title:'Equity',purpose:'Shareholder access required.');
    final api=context.watch<InvestorApi>();
    return BlocProvider<ReadBloc<EquityAccess>>(key:ObjectKey(api),
      create:(_)=>ReadBloc<EquityAccess>(()async=>EquityAccess.fromJson(await api.equity()))..add(const ReadRequested()),
      child:BlocListener<ReadBloc<EquityAccess>,ReadState<EquityAccess>>(
        listener:(context,state){
          if(state is ReadFailed<EquityAccess> && state.error is ApiException && (state.error as ApiException).status==403){
            context.read<AccessBloc>().add(const AccessRefreshRequested());
          }
        },
        child:BlocBuilder<ReadBloc<EquityAccess>,ReadState<EquityAccess>>(builder:(context,state)=>ScaffoldPage(
        screenId:'EQ-01',title:'Equity',purpose:'Your shareholder account.',
        children:[
          if(state is ReadLoading<EquityAccess>)const LinearProgressIndicator(),
          if(state is ReadFailed<EquityAccess>)const Text('Unable to verify shareholder access.'),
          if(state is ReadReady<EquityAccess> && state.value.eligible)...[
            const ShehnatCallout(message:'Equity capital statements and distributions require approved financial rules. No ownership percentage or projected return is calculated here.'),
            ScreenButton(label:'Posted treasury distributions',onPressed:()=>context.push('/profile/equity/treasury')),
          ],
          ScreenButton(label:'Refresh access',onPressed:()=>context.read<ReadBloc<EquityAccess>>().add(const ReadRequested())),
        ],
      ))),
    );
  }
}

class _StatementState {
  const _StatementState({this.value,this.busy=false,this.error});
  final EquityStatement? value;
  final bool busy;
  final String? error;
}

class _StatementCubit extends Cubit<_StatementState> {
  _StatementCubit(this.api,this.current,this.onForbidden):super(const _StatementState(busy:true));
  final InvestorApi api;
  final bool Function() current;
  final void Function() onForbidden;
  int _generation=0;
  bool _retired=false;
  @override
  Future<void> close(){_retired=true;_generation++;return super.close();}
  Future<void> load({bool more=false})async{
    if(_retired||!current()||isClosed)return;
    final prior=state.value;
    if(more&&(state.busy||prior?.nextCursor==null))return;
    final gen=++_generation;
    emit(_StatementState(value:more?prior:null,busy:true));
    try{
      final page=EquityStatement.fromJson(await api.equityStatement(before:more?prior!.nextCursor:null));
      if(!_retired&&!isClosed&&current()&&gen==_generation)emit(_StatementState(value:more?prior!.append(page):page));
    }catch(error){
      if(!_retired&&!isClosed&&current()&&gen==_generation){
        // Fail closed after any failed request; no stale protected data retained.
        emit(const _StatementState(error:'Unable to verify or load the statement. Refresh to retry.'));
        if(error is ApiException && error.status==403) onForbidden();
      }
    }
  }
}

class TreasuryProfitPage extends StatelessWidget {
  const TreasuryProfitPage({super.key});
  @override
  Widget build(BuildContext context){
    final access=context.watch<AccessBloc>();
    final auth=context.watch<AuthBloc>();
    final session=auth.state;
    if(!access.state.canAccessEquity||session is! AuthAuthenticated||!auth.isCurrentSession(session.account))return const ScaffoldPage(screenId:'EQ-07',title:'Treasury profit',purpose:'Shareholder access required.');
    final api=context.watch<InvestorApi>();
    return BlocProvider<_StatementCubit>(key:ObjectKey(api),
      create:(_)=>_StatementCubit(api,()=>auth.isCurrentSession(session.account)&&!access.isClosed&&access.state.canAccessEquity,()=>access.add(const AccessRefreshRequested()))..load(),
      child:BlocBuilder<_StatementCubit,_StatementState>(builder:(context,state)=>ScaffoldPage(
        screenId:'EQ-07',title:'Treasury profit',purpose:'Your posted shareholder settlement distributions only.',
        children:[
          const ShehnatCallout(message:'These records are posted internal ledger distributions, not a projection or confirmation of external payment. Platform treasury balances are not disclosed.'),
          if(state.busy)const LinearProgressIndicator(),
          if(state.error!=null)Text(state.error!),
          if(state.value!=null)...[
            if(state.value!.items.isEmpty)const Text('No posted shareholder distributions'),
            if(state.value!.items.isNotEmpty)
              ShehnatPanel(
                title:InvestorStrings.of(context).loadedDistributions,
                child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                  Semantics(liveRegion:true,child:Text(usdFromCents(state.value!.loadedDistributionCents))),
                  Text(InvestorStrings.of(context).distributionRecordCount(state.value!.items.length)),
                  Text(InvestorStrings.of(context).equityLoadedScope),
                  Text(InvestorStrings.of(context).equityOrderScope),
                ]),
              ),
            for(final row in state.value!.items)ShehnatPanel(title:usdFromCents(row.amountCents),child:Column(
              crossAxisAlignment:CrossAxisAlignment.start,
              children:[Text(row.postedAt),SelectableText('Distribution: ${row.id}'),SelectableText('Ledger: ${row.journalId}')],
            )),
            if(state.value!.nextCursor!=null)ScreenButton(label:InvestorStrings.of(context).loadMoreDistributions,onPressed:state.busy?null:()=>context.read<_StatementCubit>().load(more:true)),
          ],
          ScreenButton(label:'Refresh statement',onPressed:state.busy?null:()=>context.read<_StatementCubit>().load()),
        ],
      )),
    );
  }
}
