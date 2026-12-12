import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/listing_review_repository.dart';
import '../../domain/listing_review.dart';
import 'review_event.dart';
import 'review_state.dart';
final class ReviewBloc extends Bloc<ReviewEvent,ReviewState>{
 ReviewBloc(this.repo,this.id):super(const ReviewState()){on<ReviewEvent>(_handle);}
 final ListingReviewRepository repo;final String id;bool _busy=false;
 Future<void> _handle(ReviewEvent event,Emitter<ReviewState> emit)async{
   if(_busy||!repo.isCurrent||(state.requiresRefresh&&event is! ReviewLoad))return;
   final old=state;
   if(event is! ReviewLoad&&old.snapshot==null)return;
   if(event is ReviewRespond&&(!old.canWrite||!identical(old.snapshot,event.snapshot)))return;
   if(event is ReviewReopen&&(!old.canWrite||!identical(old.snapshot,event.snapshot)))return;
   if(event is ReviewWithdraw&&(!old.canWrite||!identical(old.snapshot,event.snapshot)))return;
   _busy=true;
   emit(ReviewState(snapshot:old.snapshot,history:old.history,hasMore:old.hasMore,busy:true,canWrite:old.canWrite));
   try{
     ReviewSnapshot s;bool edit=false;
     switch(event){
       case ReviewLoad():s=await repo.load(id);
       case ReviewMore():
         if(old.hasMore){
           final page=await repo.history(id,offset:old.history.length);
           final rows=appendHistory(old.snapshot!.lifecycle,old.history,page);
           if(repo.isCurrent&&!emit.isDone)emit(ReviewState(snapshot:old.snapshot,history:rows,hasMore:page.hasMore,canWrite:old.canWrite));
         }else if(!emit.isDone){emit(old);}
         return;
       case ReviewRespond():s=await repo.respond(event.snapshot,event.offer,accept:event.accept);
       case ReviewReopen():s=await repo.reopen(event.snapshot);edit=true;
       case ReviewWithdraw():s=await repo.withdraw(event.snapshot,event.reason);
     }
     bool canWrite=false;
     try{await repo.requireWriter();canWrite=true;}catch(_){}
     if(repo.isCurrent&&!emit.isDone)emit(ReviewState(snapshot:s,history:s.lifecycle.items,hasMore:s.lifecycle.hasMore,canWrite:canWrite,edit:edit&&canWrite));
   }catch(_){if(repo.isCurrent&&!emit.isDone)emit(ReviewState(snapshot:old.snapshot,history:old.history,requiresRefresh:true));}
   finally{_busy=false;}
 }
}
