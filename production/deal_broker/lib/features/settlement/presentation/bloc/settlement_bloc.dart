import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/settlement_repository.dart';
import 'settlement_event.dart';
import 'settlement_state.dart';
final class SettlementBloc extends Bloc<SettlementEvent,SettlementState>{
 SettlementBloc(this.repo,{this.listingId}):super(const SettlementState()){on<SettlementRefresh>(_refresh);}
 final SettlementRepository repo;final String? listingId;bool busy=false;
 Future<void> _refresh(SettlementRefresh event,Emitter<SettlementState> emit)async{
   if(busy||!repo.isCurrent)return;busy=true;emit(const SettlementState(loading:true));
   try{
     final id=listingId;
     final next=id==null?SettlementState(history:await repo.history()):SettlementState(summary:await repo.load(id));
     if(repo.isCurrent&&!emit.isDone)emit(next);
   }catch(_){if(repo.isCurrent&&!emit.isDone)emit(const SettlementState(unavailable:true));}
   finally{busy=false;}
 }
}
