import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/expense_repository.dart';
import '../../domain/expenses.dart';
import 'expense_event.dart';
import 'expense_state.dart';
final class ExpenseBloc extends Bloc<ExpenseEvent,ExpenseState>{
 ExpenseBloc(this.repo,this.listingId,this.shipmentId):super(const ExpenseState()){on<ExpenseEvent>(_handle);}
 final ExpenseRepository repo;final String listingId,shipmentId;bool _busy=false;
 Future<ExpenseState> load({bool uncertain=false})async{
   final p=await repo.plan(listingId,shipmentId),e=await repo.load(shipmentId),o=await repo.overruns(listingId);
   final effective=await repo.effectiveBudget(p);
   ExpenseIntent? pending;List<SavedExpenseReceipt> receipts=[];bool storageReady=false,canWrite=false;
   if(repo.allowWrites){
     try{pending=await repo.pending(shipmentId);receipts=await repo.receipts(shipmentId);storageReady=true;}catch(_){}
     try{await repo.requireManager();canWrite=true;}catch(_){}
   }
   final confirmed=await repo.plan(listingId,shipmentId);
   if(!p.sameBudget(confirmed)){throw StateError('Approved budget changed');}
   await repo.requireManager();
   return ExpenseState(plan:p,effectiveBudget:effective,expenses:e,overruns:o,pending:pending,receipts:receipts,rows:o.items,hasMore:o.hasMore,storageReady:storageReady,canWrite:canWrite,uncertain:uncertain);
 }
 Future<void> _handle(ExpenseEvent event,Emitter<ExpenseState> emit)async{
   if(_busy||!repo.isCurrent)return;final old=state;
   if(event is ExpenseSubmit&&(!old.canWrite||!old.storageReady||old.uncertain||old.pending!=null||!identical(old.plan,event.plan)))return;
   if(event is ExpenseRetry&&(!old.canWrite||!old.storageReady||old.pending==null||!sameExpenseIntent(old.pending!,event.intent)))return;
   _busy=true;emit(const ExpenseState(busy:true));
   try{
     switch(event){
       case ExpenseLoad():break;
       case ExpenseSubmit():await repo.submit(shipmentId,event.draft,reviewed:event.plan);
       case ExpenseRetry():await repo.retry(event.intent);
       case ExpenseMoreHistory():
         if(old.expenses==null||!old.expenses!.hasMore){if(!emit.isDone)emit(old);return;}
         final history=await repo.moreExpenses(shipmentId,old.expenses!);
         final confirmed=await repo.plan(listingId,shipmentId);
         if(old.plan==null||!old.plan!.sameBudget(confirmed)||await repo.effectiveBudget(confirmed)!=old.effectiveBudget){throw StateError('Approved or effective budget changed');}
         if(repo.isCurrent&&!emit.isDone)emit(ExpenseState(plan:old.plan,effectiveBudget:old.effectiveBudget,expenses:history,overruns:old.overruns,pending:old.pending,receipts:old.receipts,rows:old.rows,hasMore:old.hasMore,canWrite:old.canWrite,storageReady:old.storageReady,uncertain:old.uncertain));
         return;
       case ExpenseMore():
         if(old.overruns==null||!old.hasMore){if(!emit.isDone)emit(old);return;}
         final base=old.overruns!,p=await repo.moreOverruns(listingId,base,old.rows);
         final confirmed=await repo.plan(listingId,shipmentId);
         if(old.plan==null||!old.plan!.sameBudget(confirmed)||await repo.effectiveBudget(confirmed)!=old.effectiveBudget){throw StateError('Approved or effective budget changed');}
         if(repo.isCurrent&&!emit.isDone)emit(ExpenseState(plan:old.plan,effectiveBudget:old.effectiveBudget,expenses:old.expenses,overruns:base,pending:old.pending,receipts:old.receipts,rows:[...old.rows,...p.items],hasMore:p.hasMore,canWrite:old.canWrite,storageReady:old.storageReady,uncertain:old.uncertain));
         return;
     }
     final fresh=await load(uncertain:event is ExpenseLoad?old.uncertain:false);
     if(repo.isCurrent&&!emit.isDone)emit(fresh);
   }catch(_){
     try{final fresh=await load(uncertain:event is ExpenseMoreHistory?old.uncertain:true);if(repo.isCurrent&&!emit.isDone)emit(fresh);}
     catch(_){if(repo.isCurrent&&!emit.isDone)emit(const ExpenseState(uncertain:true));}
   }finally{_busy=false;}
 }
}
