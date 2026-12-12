import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/wallet_repository.dart';
import '../../domain/wallet.dart';
import 'wallet_event.dart';
import 'wallet_state.dart';
final class WalletBloc extends Bloc<WalletEvent,WalletState>{
 WalletBloc(this.repo):super(const WalletState()){on<WalletEvent>(_handle);}
 final WalletRepository repo;bool _busy=false;
 Future<WalletState> load({bool uncertain=false})async{
   final b=await repo.balance(),h=await repo.withdrawals();
   WithdrawalIntent? pending;List<SavedWithdrawal> receipts=[];bool ready=false;
   try{pending=await repo.pending();receipts=await repo.receipts();ready=true;}catch(_){}
   return WalletState(balance:b,rows:h.items,hasMore:h.hasMore,externalPayoutEnabled:h.externalPayoutEnabled,pending:pending,receipts:receipts,storageReady:ready,uncertain:uncertain);
 }
 Future<void> _handle(WalletEvent event,Emitter<WalletState> emit)async{
   if(_busy||!repo.isCurrent)return;final old=state;
   if(event is WalletRequest&&(!old.storageReady||old.uncertain||old.pending!=null||old.balance==null||!old.balance!.canRequest(walletCents(event.amount))))return;
   if(event is WalletRetry&&(!old.storageReady||old.pending==null||!sameWithdrawalIntent(old.pending!,event.intent)))return;
   _busy=true;emit(const WalletState(busy:true));
   try{
     switch(event){
       case WalletRefresh():break;
       case WalletRequest():await repo.request(event.destination,event.amount);
       case WalletRetry():await repo.retry(event.intent);
       case WalletMoreWithdrawals():
         if(!old.hasMore){if(!emit.isDone)emit(old);return;}
         final next=await repo.withdrawals(offset:old.rows.length);
         if(next.externalPayoutEnabled!=old.externalPayoutEnabled||next.items.any((r)=>old.rows.any((x)=>x.id==r.id)))throw StateError('Withdrawal page changed');
         if(repo.isCurrent&&!emit.isDone)emit(WalletState(balance:old.balance,rows:[...old.rows,...next.items],hasMore:next.hasMore,externalPayoutEnabled:next.externalPayoutEnabled,pending:old.pending,receipts:old.receipts,storageReady:old.storageReady,uncertain:old.uncertain));
         return;
     }
     final fresh=await load(uncertain:event is WalletRefresh?old.uncertain:false);
     if(repo.isCurrent&&!emit.isDone)emit(fresh);
   }catch(_){
     try{final fresh=await load(uncertain:true);if(repo.isCurrent&&!emit.isDone)emit(fresh);}
     catch(_){if(repo.isCurrent&&!emit.isDone)emit(const WalletState(uncertain:true));}
   }finally{_busy=false;}
 }
}
