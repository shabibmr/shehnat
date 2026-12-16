import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/api/support_reference.dart';
import 'package:shehnat_investor/participation/contribution_lock.dart';
import 'package:shehnat_investor/participation/submission.dart';
import '../data/withdrawal_data.dart';
import '../data/withdrawal_outcome.dart';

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
  bool _commandInFlight=false;
  int _generation=0;
  bool get _valid=>!_retired&&!isClosed&&current();
  @override
  Future<void> close(){_retired=true;_generation++;return super.close();}

  Future<void> load() async {
    if(_commandInFlight)return;
    await _load();
  }

  Future<void> _load() async {
    if(!_valid)return;
    final generation=++_generation;
    final receipt=state.receipt;
    emit(WithdrawalState(busy:true,receipt:receipt));
    try {
      final saved=await store.read(account);
      final data=await WithdrawalData.load(api);
      if(_valid&&generation==_generation){
        emit(WithdrawalState(data:data,intent:receipt==null?saved:null,receipt:receipt));
      }
    } catch (error) {
      if(_valid&&generation==_generation){
        emit(WithdrawalState(receipt:receipt,error:receipt==null
          ?'Unable to load withdrawal information. Refresh before continuing.${safeSupportReference(error)}'
          :'Request recorded; withdrawal history could not be refreshed. Refresh information to view it.${safeSupportReference(error)}'));
      }
    }
  }

  Future<void> loadMore() async {
    final before=state;
    final data=before.data;
    if(!_valid||_commandInFlight||before.busy||data==null||!data.history.canLoadMore)return;
    final generation=++_generation;
    emit(WithdrawalState(data:data,intent:before.intent,receipt:before.receipt,busy:true));
    try {
      final page=WithdrawalHistory.fromJson(await api.withdrawals(offset:data.history.nextOffset));
      if(_valid&&generation==_generation){
        emit(WithdrawalState(data:WithdrawalData(data.options,data.wallet,data.history.append(page)),
          intent:before.intent,receipt:before.receipt));
      }
    } catch (error) {
      if(_valid&&generation==_generation){
        final denied=error is ApiException&&(error.status==401||error.status==403);
        emit(WithdrawalState(data:denied?null:data,intent:denied?null:before.intent,
          receipt:before.receipt,
          error:'Unable to load older withdrawals. Retry or refresh.${safeSupportReference(error)}'));
      }
    }
  }

  Future<void> loadMoreBanks() async {
    final before=state;
    final data=before.data;
    final after=data?.options.nextBankCursor;
    if(!_valid||!canDispatch()||_commandInFlight||before.busy||data==null||after==null||before.intent!=null||before.receipt!=null)return;
    final generation=++_generation;
    emit(WithdrawalState(data:data,busy:true));
    try {
      final page=WithdrawalOptions.fromJson(await api.withdrawalOptions(after:after));
      if(_valid&&generation==_generation&&canDispatch()){
        emit(WithdrawalState(data:WithdrawalData(data.options.append(page),data.wallet,data.history)));
      }
    } catch (error) {
      if(_valid&&generation==_generation){
        // Refresh rather than allow a failed page to leave a stale selection.
        emit(WithdrawalState(error:'Unable to load more banks. Refresh before continuing.${safeSupportReference(error)}'));
      }
    }
  }

  /// Check the saved command without submitting or changing a financial hold.
  Future<void> recoverRecorded() async {
    final before=state;
    final intent=before.intent;
    if(!_valid||!canDispatch()||_commandInFlight||before.busy||intent==null||before.receipt!=null)return;
    if(!_active.add(account))return;
    _commandInFlight=true;
    _generation++;
    emit(WithdrawalState(data:before.data,intent:intent,busy:true));
    try {
      final acquired=await withContributionLock(account,'withdrawal-request',() async {
        if(!_valid||!canDispatch())return;
        final saved=await store.read(account);
        if(saved==null||!saved.matches(intent))throw StateError('Saved request changed');
        if(!_valid||!canDispatch())return;
        final receipt=readWithdrawalOutcome(await api.withdrawalOutcome(
          bankId:saved.bankId,bankVersion:saved.bankVersion,amountCents:saved.amountCents,idempotencyKey:saved.key));
        if(!_valid||!canDispatch())return;
        if(receipt==null){
          emit(WithdrawalState(data:before.data,intent:intent,
            error:'No recorded outcome found. The original result is unresolved; keep this saved request.'));
          return;
        }
        // Only an exact recorded receipt can release the matching saved intent.
        final stored=await store.read(account);
        if(!_valid||!canDispatch())return;
        if(stored==null||!stored.matches(intent))throw StateError('Saved request changed');
        try {await store.clear(account);} catch (_) {}
        if(_valid&&canDispatch()){
          emit(WithdrawalState(receipt:receipt,busy:true));
          await _load();
        }
      });
      if(_valid&&state.busy){
        emit(WithdrawalState(data:before.data,intent:intent,
          error:acquired?'Outcome not confirmed. Refresh access and keep the saved request.':'Another window is resolving this request. Refresh before continuing.'));
      }
    } catch(error) {
      if(_valid){
        emit(WithdrawalState(data:before.data,intent:intent,
          error:'Unable to confirm the saved request. Do not create another.${safeSupportReference(error)}'));
      }
    } finally {_commandInFlight=false;_active.remove(account);}
  }

  Future<void> confirm({VerifiedBank? bank,String? input}) async {
    final before=state;
    if(!_valid||_commandInFlight||!canDispatch()||before.busy||before.data==null||before.receipt!=null)return;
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
    _commandInFlight=true;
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
        if(_valid){
          // Never turn a confirmed receipt into an unresolved command if reads fail.
          emit(WithdrawalState(receipt:receipt,busy:true));
          await _load();
        }
      });
      if(_valid&&state.busy){emit(WithdrawalState(data:data,intent:retained,
        error:acquired?'Request not dispatched. Refresh access before continuing.':'Another window is resolving a withdrawal. Refresh before continuing.'));}
    } catch (error) {
      if(_valid){
        final refusedReplay=retry!=null&&retained!=null&&error is ApiException&&error.status>=400&&error.status<500&&
          const {'withdrawal_rejected','withdrawal_forbidden','financial_execution_disabled','invalid_request'}.contains(error.code);
        final message=retained==null?'Request was not confirmed. Refresh before trying again.':refusedReplay
          ?'The server refused this retry. The original outcome remains unresolved. Check the recorded outcome or contact support; do not create another.'
          :'Result is unresolved. Retry only this saved request; do not create another.';
        emit(WithdrawalState(data:data,intent:retained,error:'$message${safeSupportReference(error)}'));
      }
    } finally {_commandInFlight=false;_active.remove(account);}
  }
}
