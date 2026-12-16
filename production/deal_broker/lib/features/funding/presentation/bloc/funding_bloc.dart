import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/funding_repository.dart';
import '../../domain/funding.dart';
import 'funding_event.dart';
import 'funding_state.dart';
final class FundingBloc extends Bloc<FundingEvent,FundingState>{
 FundingBloc(this.repo,this.id):super(const FundingState()){on<FundingEvent>(_handle);}
 final FundingRepository repo;final String id;bool _busy=false;
 Future<FundingState> _load({bool uncertain=false})async{
   final snapshot=await repo.load(id),pending=repo.allowWrites?await repo.pending(id):null,confirmed=repo.allowWrites?await repo.confirmed(id):null;
   bool allowed=false;try{await repo.requireWriter();allowed=true;}catch(_){}
   return FundingState(snapshot:snapshot,pending:pending,confirmed:confirmed,canWrite:allowed,uncertain:uncertain&&confirmed==null);
 }
 Future<void> _handle(FundingEvent event,Emitter<FundingState> emit)async{
   if(_busy||!repo.isCurrent)return;
   final old=state;
   if(event is FundingPay&&(!old.canWrite||old.uncertain||old.pending!=null||old.confirmed!=null||!identical(old.snapshot,event.snapshot)))return;
   if(event is FundingRetry&&(!old.canWrite||old.pending==null||!sameDepositIntent(old.pending!,event.intent)))return;
   _busy=true;emit(FundingState(snapshot:old.snapshot,pending:old.pending,confirmed:old.confirmed,busy:true,canWrite:old.canWrite,uncertain:old.uncertain));
   try{
     switch(event){
       case FundingLoad():break;
       case FundingPay():await repo.pay(event.snapshot);
       case FundingRetry():await repo.retryPending(event.intent);
     }
     final fresh=await _load(uncertain:old.uncertain);
     if(repo.isCurrent&&!emit.isDone)emit(fresh);
   }catch(_){
     try{
       final fresh=await _load(uncertain:true);
       if(repo.isCurrent&&!emit.isDone)emit(fresh);
     }catch(_){if(repo.isCurrent&&!emit.isDone)emit(const FundingState(error:true,uncertain:true));}
   }finally{_busy=false;}
 }
}
