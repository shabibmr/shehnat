import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/participation/contribution_lock.dart';
import 'package:shehnat_investor/participation/submission.dart';
import '../data/withdrawal_data.dart';

class WithdrawalState {
  const WithdrawalState({this.data,this.intent,this.receipt,this.busy=false,this.error});
  final WithdrawalData? data;
  final WithdrawalIntent? intent;
  final WithdrawalReceipt? receipt;
  final bool busy;
  final String? error;
}

class WithdrawalCubit extends Cubit<WithdrawalState> {
  WithdrawalCubit(this.api,this.account,this.store,{required this.current,required this.canDispatch})
    : super(const WithdrawalState(busy:true));
  final InvestorApi api;
  final String account;
  final WithdrawalStore store;
  final bool Function() current,canDispatch;
  static final _active=<String>{};
  bool _retired=false;
  int _generation=0;
  bool _command=false;
  bool get _valid=>!_retired&&!isClosed&&current();
  @override
  Future<void> close(){_retired=true;_generation++;return super.close();}

  Future<void> load() async {
    if(!_valid||_command)return;
    final generation=++_generation;
    emit(const WithdrawalState(busy:true));
    try {
      final saved=await store.read(account);
      final data=await WithdrawalData.load(api);
      if(_valid&&generation==_generation)emit(WithdrawalState(data:data,intent:saved));
    } catch(error) {
      if(_valid&&generation==_generation)emit(WithdrawalState(error:'Unable to load withdrawal information. Refresh before continuing.${safeSupportReference(error)}'));
    }
  }

  Future<void> more() async {
    final before=state;
    final data=before.data;
    if(!_valid||_command||before.busy||data==null||!data.history.hasMore)return;
    final generation=++_generation;
    emit(WithdrawalState(data:data,intent:before.intent,receipt:before.receipt,busy:true));
    try {
      final page=WithdrawalHistory.fromJson(await api.withdrawals(offset:data.history.nextOffset));
      if(_valid&&generation==_generation) {
        emit(WithdrawalState(
          data:WithdrawalData(data.options,data.wallet,data.history.append(page)),
          intent:before.intent,receipt:before.receipt));
      }
    } catch(error) {
      if(!_valid||generation!=_generation)return;
      final denied=error is SessionRevoked||(error is ApiException&&(error.status==401||error.status==403));
      emit(WithdrawalState(data:denied?null:data,intent:denied?null:before.intent,
        receipt:denied?null:before.receipt,error:'Unable to load older withdrawals. Refresh or retry.${safeSupportReference(error)}'));
    }
  }

  Future<void> confirm({VerifiedBank? bank,String? input}) async {
    final before=state;
    if(!_valid||!canDispatch()||before.busy||before.data==null||before.receipt!=null)return;
    final data=before.data!;
    final retry=before.intent;
    WithdrawalIntent intent;
    try {
      if(retry!=null){intent=retry;}
      else {
        if(!data.canRequest||bank==null||input==null||
            !data.options.banks.any((b)=>b.id==bank.id&&b.version==bank.version)){return;}
        intent=WithdrawalIntent(bank.id,bank.version,validatedWithdrawalAmount(input,data),newContributionKey());
      }
    } catch (_) {
      emit(WithdrawalState(data:data,error:'Enter a positive USD amount within the available balance and request limit.'));
      return;
    }
    if(!_active.add(account))return;
    _command=true;
    _generation++;
    emit(WithdrawalState(data:data,intent:retry,busy:true));
    var retained=retry;
    try {
      final acquired=await withContributionLock(account,'withdrawal-request',() async {
        if(!_valid||!canDispatch())return;
        final saved=await store.read(account);
        if(saved!=null && !saved.matches(intent)){
          retained=saved;
          throw StateError('A different saved request requires recovery');
        }
        if(retry!=null && saved==null)throw StateError('Saved request changed; refresh');
        if(saved==null) {
          await store.write(account,intent);
          retained=intent;
        } else {retained=saved;}
        if(!_valid||!canDispatch())return;
        WithdrawalReceipt receipt;
        try {
          receipt=WithdrawalReceipt.fromJson(await api.requestWithdrawal(
            bankId:intent.bankId,bankVersion:intent.bankVersion,amountCents:intent.amountCents,idempotencyKey:intent.key));
        } catch (error) {
          // Only a known first-attempt rejection can release a saved command.
          // Unknown results and every rejected replay retain the exact payload.
          if(retry==null&&saved==null&&error is ApiException&&
              const {'withdrawal_rejected','withdrawal_forbidden','financial_execution_disabled','invalid_request'}.contains(error.code)){
            final stored=await store.read(account);
            if(stored!=null&&stored.matches(intent)){await store.clear(account);retained=null;}
          }
          rethrow;
        }
        try {
          final stored=await store.read(account);
          if(stored!=null&&stored.matches(intent)){await store.clear(account);}
        } catch (_) {}
        if(_valid)emit(WithdrawalState(data:data,receipt:receipt));
      });
      if(_valid&&state.busy){emit(WithdrawalState(data:data,intent:retained,
        error:acquired?'Request not dispatched. Refresh access before continuing.':'Another window is resolving a withdrawal. Refresh before continuing.'));}
    } catch(error) {
      if(_valid){emit(WithdrawalState(data:data,intent:retained,
        error:(retained==null?'Request was not confirmed. Refresh before trying again.':'Result is unresolved. Retry only this saved request; do not create another.')+safeSupportReference(error)));}
    } finally {_command=false;_active.remove(account);}
  }
}
