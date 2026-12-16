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
   final revision=await repo.approvedScope(listingId,shipmentId);
   final s=await repo.load(shipmentId),id=s.sale?.id;
   final r=id==null?<String,dynamic>{'items':[],'hasMore':false}:await repo.receipts(id),f=id==null?<String,dynamic>{'items':[],'hasMore':false}:await repo.shortfalls(id),p=await repo.proceeds(listingId);
   SalesIntent? sp,lp;List<SalesSubmission> submissions=[];bool storage=false,write=false;
   if(repo.allowWrites){
     try{sp=await repo.pending(shipmentId);lp=await repo.pending(listingId);submissions=[...await repo.submissions(shipmentId),...await repo.submissions(listingId)];storage=true;}catch(_){}
     try{await repo.requireManager();write=true;}catch(_){}
   }
   final confirmedProceeds=await repo.proceeds(listingId);
   if(id!=null){
     for(final pair in [(r,await repo.receipts(id)),(f,await repo.shortfalls(id))]){
       final before=rows(pair.$1),after=rows(pair.$2);
       if(pair.$1['hasMore']!=pair.$2['hasMore']||before.length!=after.length||!List.generate(before.length,(i)=>sameSalesFields(before[i],after[i])).every((v)=>v)){throw StateError('Collection history changed');}
     }
   }
   if(await repo.approvedScope(listingId,shipmentId)!=revision||!s.sameRead(await repo.load(shipmentId))||!p.sameTotals(confirmedProceeds)||!p.sameSourcePage(confirmedProceeds)){throw StateError('Sales snapshot changed');}
   return SalesState(approvedRevision:revision,snapshot:s,proceeds:p,receipts:rows(r),shortfalls:rows(f),utilizations:p.items,sources:p.receipts,sourceMore:p.receiptsHasMore,receiptMore:r['hasMore']==true,shortfallMore:f['hasMore']==true,proceedsMore:p.hasMore,shipmentPending:sp,listingPending:lp,submissions:submissions,storageReady:storage,canWrite:write,uncertain:uncertain);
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
         var r=old.receipts,f=old.shortfalls,p=old.utilizations,source=old.sources,rm=old.receiptMore,fm=old.shortfallMore,pm=old.proceedsMore,sm=old.sourceMore;
         final revision=await repo.approvedScope(listingId,shipmentId);
         if(old.approvedRevision!=revision||old.snapshot==null||!old.snapshot!.sameRead(await repo.load(shipmentId))){throw StateError('Sale changed');}
         if(event.kind=='receipt'&&id!=null&&rm){final page=await repo.moreHistory((offset)=>repo.receipts(id,offset:offset),r);r=[...r,...rows(page)];rm=page['hasMore']==true;}
         if(event.kind=='shortfall'&&id!=null&&fm){final page=await repo.moreHistory((offset)=>repo.shortfalls(id,offset:offset),f);f=[...f,...rows(page)];fm=page['hasMore']==true;}
         if(event.kind=='proceeds'&&pm){
           final base=old.proceeds!;
           final page=await repo.moreHistory((offset)async{
             final current=await repo.proceeds(listingId,offset:offset);
             if(!base.sameTotals(current)){throw StateError('Proceeds changed');}
             return {'items':current.items,'hasMore':current.hasMore};
           },p);
           p=[...p,...rows(page)];pm=page['hasMore']==true;
         }
         if(event.kind=='source'&&sm){
           final page=await repo.moreSources(listingId,old.proceeds!,source);
           source=[...source,...rows(page)];sm=page['hasMore']==true;
         }
         final confirmedProceeds=await repo.proceeds(listingId);
         if(await repo.approvedScope(listingId,shipmentId)!=revision||!old.snapshot!.sameRead(await repo.load(shipmentId))||!old.proceeds!.sameTotals(confirmedProceeds)||!old.proceeds!.sameSourcePage(confirmedProceeds)){throw StateError('Sales snapshot changed');}
         if(repo.isCurrent&&!emit.isDone)emit(SalesState(approvedRevision:revision,snapshot:old.snapshot,proceeds:old.proceeds,receipts:r,shortfalls:f,utilizations:p,sources:source,sourceMore:sm,receiptMore:rm,shortfallMore:fm,proceedsMore:pm,shipmentPending:old.shipmentPending,listingPending:old.listingPending,submissions:old.submissions,storageReady:old.storageReady,canWrite:old.canWrite,uncertain:old.uncertain));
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
