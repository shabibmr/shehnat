import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import '../../data/discovery_repository.dart';
import 'discovery_event.dart';
import 'discovery_state.dart';

final class DiscoveryBloc extends Bloc<DiscoveryEvent,DiscoveryState> {
  DiscoveryBloc(this.repository,{required this.isCurrent}):super(const DiscoveryState()){
    on<DiscoveryRefreshRequested>(_refresh);
    on<DiscoveryMoreRequested>(_more);
    on<DiscoveryFiltersChanged>((event,emit){
      if(!isCurrent())return;
      emit(DiscoveryState(data:state.data,loading:state.loading,failed:state.failed,
        loadingMore:state.loadingMore,pageFailed:state.pageFailed,
        query:event.query,category:event.category,origin:event.origin,destination:event.destination));
    });
  }
  final DiscoveryRepository repository;
  final bool Function() isCurrent;
  int _generation=0;
  Future<void> _more(DiscoveryMoreRequested event,Emitter<DiscoveryState> emit) async {
    final current=state.data;
    if(!isCurrent()||current==null||!current.hasMore||state.loading||state.loadingMore)return;
    final generation=++_generation;
    emit(DiscoveryState(data:current,loading:false,loadingMore:true,query:state.query,
      category:state.category,origin:state.origin,destination:state.destination));
    try {
      final data=await repository.loadMore(current);
      if(!emit.isDone&&isCurrent()&&generation==_generation){
        emit(DiscoveryState(data:data,loading:false,query:state.query,
          category:state.category,origin:state.origin,destination:state.destination));
      }
    }catch(error){
      if(!emit.isDone&&isCurrent()&&generation==_generation){
        final invalidate=error is SessionRevoked||(error is ApiException&&
          (error.status==401||error.status==403||error.status==404||error.code=='discovery_page_changed'));
        emit(DiscoveryState(data:invalidate?null:current,loading:false,failed:invalidate,pageFailed:!invalidate,
          query:state.query,category:state.category,origin:state.origin,destination:state.destination));
      }
    }
  }
  Future<void> _refresh(DiscoveryRefreshRequested event,Emitter<DiscoveryState> emit) async {
    if(!isCurrent())return;
    final generation=++_generation;
    emit(DiscoveryState(query:state.query,category:state.category,origin:state.origin,destination:state.destination));
    try {
      final data=await repository.load();
      if(!emit.isDone&&isCurrent()&&generation==_generation){
        emit(DiscoveryState(data:data,loading:false,query:state.query,
          category:data.categories.containsKey(state.category)?state.category:null,
          origin:data.countries.containsKey(state.origin)?state.origin:null,
          destination:data.countries.containsKey(state.destination)?state.destination:null));
      }
    }catch(_){
      if(!emit.isDone&&isCurrent()&&generation==_generation){
        emit(DiscoveryState(loading:false,failed:true,query:state.query,category:state.category,origin:state.origin,destination:state.destination));
      }
    }
  }
}
