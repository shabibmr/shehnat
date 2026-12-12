import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/listings.dart';
import '../../data/listings_repository.dart';
import 'listings_event.dart';
import 'listings_state.dart';
final class ListingsBloc extends Bloc<ListingsEvent,ListingsState>{
  ListingsBloc(this.repository):super(const ListingsLoading()){
    on<ListingsEvent>(_handle);
  }
  final ListingsRepository repository;
  bool _busy=false;
  ListingsSnapshot? _beforeUncertain;
  Future<void> _handle(ListingsEvent event,Emitter<ListingsState> emit)async{
    if(_busy||!repository.isCurrent)return;
    final old=state;
    if(event is ListingDraftRequested&&(old is! ListingsReady||!old.canCreate||old.recoveryRequired))return;
    if(event is ListingRecoveryAcknowledged){
      if(old is ListingsReady&&old.recoveryRequired){
        _beforeUncertain=null;
        emit(ListingsReady(old.snapshot,canCreate:old.canCreate));
      }
      return;
    }
    _busy=true;
    emit(event is ListingDraftRequested?const ListingsCreating():const ListingsLoading());
    try{
      OwnedListing? created;
      if(event is ListingDraftRequested){
        _beforeUncertain=(old as ListingsReady).snapshot;
        created=await repository.createDraft();
      }
      final snapshot=await repository.load();
      final canCreate=await repository.canWrite();
      if(created!=null)_beforeUncertain=null;
      final before=_beforeUncertain;
      if(repository.isCurrent&&!emit.isDone){emit(ListingsReady(snapshot,created:created,canCreate:canCreate,
        recoveryRequired:before!=null,recoveryCandidates:before==null?const []:draftCandidates(before,snapshot)));}
    }catch(_){
      if(repository.isCurrent&&!emit.isDone)emit(ListingsFailure(uncertainCreate:_beforeUncertain!=null));
    }finally{_busy=false;}
  }
}
