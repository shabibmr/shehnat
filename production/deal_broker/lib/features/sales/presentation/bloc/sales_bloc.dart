import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/sales_repository.dart';
import '../../domain/sales.dart';
import 'sales_event.dart';
import 'sales_state.dart';
final class SalesBloc extends Bloc<SalesEvent,SalesState>{
 SalesBloc(this.repo,this.listingId,this.shipmentId):super(const SalesState()){on<SalesEvent>(_handle);}
 final SalesRepository repo;final String listingId,shipmentId;bool _busy=false;
 List<SalesJson> rows(SalesJson p)=>(p['items'] as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList();
 Future<SalesState> load({bool uncertain=false})async{
   await repo.requireScope(listingId,shipmentId);
   final s=await repo.load(shipmentId),id=s.sale?.id;
   final r=id==null?<String,dynamic>{'items':[],'hasMore':false}:await repo.receipts(id),f=id==null?<String,dynamic>{'items':[],'hasMore':false}:await repo.shortfalls(id),p=await repo.proceeds(listingId);
   SalesIntent? sp,lp;List<SalesSubmission> submissions=[];bool storage=false,write=false;
   if(repo.allowWrites){
     try{sp=await repo.pending(shipmentId);lp=await repo.pending(listingId);submissions=[...await repo.submissions(shipmentId),...await repo.submissions(listingId)];storage=true;}catch(_){}
     try{await repo.requireManager();write=true;}catch(_){}
   }
   await repo.requireManager();
   return SalesState(snapshot:s,proceeds:p,receipts:rows(r),shortfalls:rows(f),utilizations:p.items,receiptMore:r['hasMore']==true,shortfallMore:f['hasMore']==true,proceedsMore:p.hasMore,shipmentPending:sp,listingPending:lp,submissions:submissions,storageReady:storage,canWrite:write,uncertain:uncertain);
 }
 Future<void> _handle(SalesEvent event,Emitter<SalesState> emit)async{
   if(_busy||!repo.isCurrent)return;final old=state;
   if(event is! SalesLoad&&event is! SalesMore){
     if(!old.canWrite||!old.storageReady)return;
     if(event is SalesRetry){
       final pending=event.intent.scopeId==shipmentId?old.shipmentPending:event.intent.scopeId==listingId?old.listingPending:null;
       if(pending==null||!sameSalesIntent(pending,event.intent))return;
     }else if(old.uncertain||old.shipmentPending!=null||old.listingPending!=null){return;}
   }
   _busy=true;emit(const SalesState(busy:true));
   try{
     switch(event){
       case SalesLoad():break;
       case SalesInvoice():if(!identical(old.snapshot,event.reviewed))throw StateError('Review changed');await repo.submitInvoice(event.reviewed,event.draft);
       case SalesReceipt():if(!identical(old.snapshot,event.reviewed))throw StateError('Review changed');await repo.submitReceipt(event.reviewed,event.draft);
       case SalesRetry():await repo.retry(event.intent);
       case SalesCorrect():await repo.correctReceipt(shipmentId,old.snapshot!.sale!.id,event.record,event.evidence);
       case SalesProceeds():await repo.proposeProceeds(listingId,shipmentId,event.draft);
       case SalesMore():
         final id=old.snapshot?.sale?.id;
         var r=old.receipts,f=old.shortfalls,p=old.utilizations,rm=old.receiptMore,fm=old.shortfallMore,pm=old.proceedsMore;
         List<SalesJson> append(List<SalesJson> a,List<SalesJson> b){
           if(b.any((x)=>a.any((y)=>x['id']==y['id'])))throw StateError('Page changed');return [...a,...b];
         }
         if(event.kind=='receipt'&&id!=null&&rm){final page=await repo.receipts(id,offset:r.length);r=append(r,rows(page));rm=page['hasMore']==true;}
         if(event.kind=='shortfall'&&id!=null&&fm){final page=await repo.shortfalls(id,offset:f.length);f=append(f,rows(page));fm=page['hasMore']==true;}
         if(event.kind=='proceeds'&&pm){
           final page=await repo.proceeds(listingId,offset:p.length),base=old.proceeds!;
           if(page.available!=base.available||page.received!=base.received||page.reconciliation!=base.reconciliation)throw StateError('Proceeds changed');
           p=append(p,page.items);pm=page.hasMore;
         }
         if(repo.isCurrent&&!emit.isDone)emit(SalesState(snapshot:old.snapshot,proceeds:old.proceeds,receipts:r,shortfalls:f,utilizations:p,receiptMore:rm,shortfallMore:fm,proceedsMore:pm,shipmentPending:old.shipmentPending,listingPending:old.listingPending,submissions:old.submissions,storageReady:old.storageReady,canWrite:old.canWrite,uncertain:old.uncertain));
         return;
     }
     final fresh=await load(uncertain:event is SalesLoad?old.uncertain:false);
     if(repo.isCurrent&&!emit.isDone)emit(fresh);
   }catch(_){
     try{final fresh=await load(uncertain:true);if(repo.isCurrent&&!emit.isDone)emit(fresh);}
     catch(_){if(repo.isCurrent&&!emit.isDone)emit(const SalesState(uncertain:true));}
   }finally{_busy=false;}
 }
}
