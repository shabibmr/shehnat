import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/api/support_reference.dart';
import 'package:shehnat_investor/models/json_read.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import '../data/inbox.dart';

final class InboxState {
  InboxState({List<InboxItem> items=const [],this.cursor,this.unreadCount='0',
    this.unreadOnly=false,this.loading=false,this.busy=false,this.countFresh=false,this.error})
    : items=List.unmodifiable(items);
  final List<InboxItem> items;
  final String? cursor,error;
  final String unreadCount;
  final bool unreadOnly,loading,busy,countFresh;
}

final class InboxCubit extends Cubit<InboxState> {
  InboxCubit(this.api,{required this.current}):super(InboxState(loading:true));
  final InvestorApi api;
  final bool Function() current;
  int _generation=0;
  int _loadedPages=0;
  bool _retired=false;
  bool _marking=false;
  bool get _active=>!_retired&&!isClosed&&current();
  @override
  Future<void> close(){_retired=true;_generation++;return super.close();}
  bool _denied(Object error)=>error is SessionRevoked ||
    (error is ApiException && (error.status==401||error.status==403));

  Future<void> refresh({bool? unread}) async {
    if (_marking) return;
    await _load(false,unread??state.unreadOnly,
      pages:unread==null&&_loadedPages>0?_loadedPages:1);
  }
  Future<void> more() async {
    if(state.loading||state.busy||state.cursor==null)return;
    await _load(true,state.unreadOnly);
  }

  Future<void> _load(bool more,bool unread,{int pages=1}) async {
    if(!_active)return;
    final prior=state;
    final gen=++_generation;
    final cursor=more?prior.cursor:null;
    emit(InboxState(items:more?prior.items:const [],cursor:cursor,unreadOnly:unread,
      unreadCount:more?prior.unreadCount:'0',countFresh:more&&prior.countFresh,loading:!more,busy:more));
    try{
      // Explicit refresh rebuilds the loaded depth rather than mixing old
      // read markers with a fresh first page. Each page is an authoritative
      // read, not a cross-page snapshot; the final cursor allows continuation.
      final merged=<String,InboxItem>{if(more)for(final i in prior.items)i.id:i};
      var before=cursor;
      var loaded=0;
      var count='0';
      do {
        final page=InboxPage.fromJson(await api.notifications(before:before,unread:unread));
        if(!_active||gen!=_generation)return;
        var previous=before?.toLowerCase();
        for(final item in page.items){
          final key=item.id.toLowerCase();
          if(previous!=null&&key.compareTo(previous)>=0){
            throw const FormatException('Non-advancing notification page');
          }
          if(unread&&item.readAt!=null)throw const FormatException('Unexpected read item');
          if(merged.keys.any((existing)=>existing.toLowerCase()==key))throw const FormatException('Repeated notification');
          merged[item.id]=item;
          previous=key;
        }
        if(before!=null&&page.nextCursor!=null&&page.nextCursor!.toLowerCase().compareTo(before.toLowerCase())>=0){
          throw const FormatException('Non-advancing cursor');
        }
        before=page.nextCursor;
        count=page.unreadCount;
        loaded++;
      } while(!more&&loaded<pages&&before!=null);
      _loadedPages=more?_loadedPages+loaded:loaded;
      emit(InboxState(items:merged.values.toList(),cursor:before,unreadOnly:unread,unreadCount:count,countFresh:true));
    }catch(error){
      if(!_active||gen!=_generation)return;
      final retain=more&&!_denied(error);
      if(!retain)_loadedPages=0;
      emit(InboxState(items:retain?prior.items:const [],cursor:retain?cursor:null,
        unreadOnly:unread,unreadCount:retain?prior.unreadCount:'0',error:'Unable to load notifications. Try again.${safeSupportReference(error)}'));
    }
  }

  Future<void> markRead(String id) async {
    final prior=state;
    if(!_active||prior.busy||prior.loading||!prior.items.any((i)=>i.id==id&&i.readAt==null))return;
    _marking=true;
    final gen=++_generation;
    String? confirmedAt;
    emit(InboxState(items:prior.items,cursor:prior.cursor,unreadOnly:prior.unreadOnly,
      unreadCount:prior.unreadCount,countFresh:prior.countFresh,busy:true));
    try{
      final result=await api.markNotificationRead(id);
      final readAt=reqString(result,'readAt');
      InboxItem.validateTimestamp(readAt);
      if(reqString(result,'id')!=id){
        throw const FormatException('Invalid read receipt');
      }
      if(!_active||gen!=_generation)return;
      confirmedAt=readAt;
      // Fetch an authoritative count without dropping older loaded pages.
      // Keep the existing continuation boundary; explicit refresh starts a new traversal.
      final fresh=InboxPage.fromJson(await api.notifications(unread:prior.unreadOnly));
      if(!_active||gen!=_generation)return;
      if(prior.unreadOnly&&fresh.items.any((item)=>item.readAt!=null)){
        throw const FormatException('Unexpected read item');
      }
      final merged=<String,InboxItem>{
        for(final item in prior.items)item.id:item,
        for(final item in fresh.items)item.id:item,
      };
      if(prior.unreadOnly){
        merged.remove(id);
      }else{
        final item=merged[id];
        if(item!=null)merged[id]=item.read(readAt);
      }
      final items=merged.values.where((item)=>!prior.unreadOnly||item.readAt==null).toList()
        ..sort((a,b)=>b.id.toLowerCase().compareTo(a.id.toLowerCase()));
      emit(InboxState(items:items,cursor:prior.cursor,unreadOnly:prior.unreadOnly,
        unreadCount:fresh.unreadCount,countFresh:true));
    }catch(error){
      if(!_active||gen!=_generation)return;
      final retain=!_denied(error);
      if(!retain) {
        _loadedPages=0;
      }
      final confirmed=confirmedAt;
      final items=retain
        ? [for(final item in prior.items)
            if(confirmed==null||!prior.unreadOnly||item.id!=id)
              if(confirmed!=null&&item.id==id) item.read(confirmed) else item]
        : <InboxItem>[];
      final message=confirmed==null
        ? 'Read status not confirmed. Refresh or retry.'
        : 'Read acknowledged. The unread count could not be refreshed. Refresh notifications.';
      // A confirmed read receipt is independent of the subsequent count read.
      // Never restore an acknowledged row to unread or guess a new count.
      emit(InboxState(items:items,cursor:retain?prior.cursor:null,
        unreadOnly:prior.unreadOnly,unreadCount:retain?prior.unreadCount:'0',
        error:'$message${safeSupportReference(error)}'));
    }finally{
      _marking=false;
    }
  }
}
