import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../data/listings_repository.dart';
import 'editor_event.dart';
import 'editor_state.dart';
final class ListingEditorBloc extends Bloc<ListingEditorEvent,ListingEditorState>{
  ListingEditorBloc(this.repo,this.id):super(const ListingEditorLoading()){
    on<ListingEditorLoad>((event,emit)async{
      if(_busy||!repo.isCurrent)return;
      _busy=true;emit(const ListingEditorLoading());
      try{final result=await repo.editor(id);if(repo.isCurrent&&!emit.isDone)emit(ListingEditorReady(result));}
      catch(_){if(repo.isCurrent&&!emit.isDone)emit(const ListingEditorFailure());}
      finally{_busy=false;}
    });
  }
  final ListingsRepository repo;final String id;bool _busy=false;
}
