import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/shipment_repository.dart';
import '../../domain/shipment_execution.dart';
import 'operations_event.dart';
import 'operations_state.dart';
final class OperationsBloc extends Bloc<OperationsEvent,OperationsState>{
 OperationsBloc(this.repo,this.listingId,this.shipmentId):super(const OperationsState()){on<OperationsEvent>(_handle);}
 final ShipmentRepository repo;final String listingId,shipmentId;bool _busy=false;
 Future<void> _handle(OperationsEvent event,Emitter<OperationsState> emit)async{
   if(_busy||!repo.isCurrent)return;
   final old=state;
   if(event is OperationsMore&&(old.workspace==null||old.requiresRefresh))return;
   if(event is OperationsCommand&&(!old.canWrite||old.requiresRefresh||!identical(old.workspace,event.workspace)))return;
   _busy=true;emit(OperationsState(workspace:old.workspace,busy:true));
   try{
     final ShipmentWorkspace w;
     switch(event){
       case OperationsLoad():w=await repo.load(listingId,shipmentId);
       case OperationsMore():w=await repo.load(listingId,shipmentId,moreFrom:old.workspace);
       case OperationsCommand():w=await repo.command(listingId,event.workspace,event.step,complete:event.complete,evidence:event.evidence);
     }
     bool canWrite=false;try{if(repo.allowWrites){await repo.requireManager();canWrite=true;}}catch(_){}
     if(repo.isCurrent&&!emit.isDone)emit(OperationsState(workspace:w,canWrite:canWrite));
   }catch(_){if(repo.isCurrent&&!emit.isDone)emit(OperationsState(workspace:old.workspace,requiresRefresh:true));}
   finally{_busy=false;}
 }
}
