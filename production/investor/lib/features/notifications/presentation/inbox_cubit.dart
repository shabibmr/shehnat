import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/api/support_reference.dart';
import 'package:shehnat_investor/models/json_read.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import '../data/inbox.dart';

final class InboxState {
  InboxState({List<InboxItem> items=const [],this.cursor,this.unreadCount,
    this.unreadOnly=false,this.loading=false,this.busy=false,this.error})
    : items=List.unmodifiable(items);
  final List<InboxItem> items;
  final String? cursor,error;
  final String? unreadCount;
  final bool unreadOnly,loading,busy;
}

final class InboxCubit extends Cubit<InboxState> {
  InboxCubit(this.api,{required this.current}):super(InboxState(loading:true));
  final InvestorApi api;
  final bool Function() current;
  int _generation=0;
  int _loadedPages=0;
  bool _retired=false;
  bool get _active=>!_retired&&!isClosed&&current();
  @override
  Future<void> close(){_retired=true;_generation++;return super.close();}
  bool _denied(Object error)=>error is SessionRevoked ||
    (error is ApiException && (error.status==401||error.status==403));

  Future<void> refresh({bool? unread})=>_load(false,unread??state.unreadOnly,
    pages:unread==null&&_loadedPages>0?_loadedPages:1);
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
      unreadCount:more?prior.unreadCount:null,loading:!more,busy:more));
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
      emit(InboxState(items:merged.values.toList(),cursor:before,unreadOnly:unread,unreadCount:count));
    }catch(error){
      if(!_active||gen!=_generation)return;
      final retain=more&&!_denied(error);
      if(!retain)_loadedPages=0;
      emit(InboxState(items:retain?prior.items:const [],cursor:retain?cursor:null,
        unreadOnly:unread,unreadCount:null,error:InvestorStrings().unableToLoadNotificationsTry(safeSupportReference(error))));
    }
  }

  Future<void> markRead(String id) async {
    final prior=state;
    if(!_active||prior.busy||prior.loading||!prior.items.any((i)=>i.id==id&&i.readAt==null))return;
    final gen=++_generation;
    emit(InboxState(items:prior.items,cursor:prior.cursor,unreadOnly:prior.unreadOnly,
      unreadCount:prior.unreadCount,busy:true));
    try{
      final result=await api.markNotificationRead(id);
      final readAt=reqString(result,'readAt');
      InboxItem.validateTimestamp(readAt);
      if(reqString(result,'id')!=id){
        throw const FormatException('Invalid read receipt');
      }
      if(!_active||gen!=_generation)return;
      await _reloadLoadedPages(gen,prior.unreadOnly);
    }catch(error){
      if(!_active||gen!=_generation)return;
      // The notice is gone on the server, so the list on screen is out of date.
      if(error is ApiException&&error.status==404){
        await refresh();
        return;
      }
      final retain=!_denied(error);
      if(!retain)_loadedPages=0;
      emit(InboxState(items:retain?prior.items:const [],cursor:retain?prior.cursor:null,
        unreadOnly:prior.unreadOnly,unreadCount:null,error:InvestorStrings().readStatusNotConfirmedRefresh(safeSupportReference(error))));
    }
  }

  /// Marks every currently loaded unread notice read using the single-notice
  /// endpoint until a bulk backend endpoint is available.
  Future<void> markAllRead() async {
    final prior=state;
    final unreadIds=[for(final i in prior.items)if(i.readAt==null)i.id];
    if(!_active||prior.busy||prior.loading||unreadIds.isEmpty)return;
    final gen=++_generation;
    emit(InboxState(items:prior.items,cursor:prior.cursor,unreadOnly:prior.unreadOnly,
      unreadCount:prior.unreadCount,busy:true));
    try{
      for(final id in unreadIds){
        try{
          final result=await api.markNotificationRead(id);
          final readAt=reqString(result,'readAt');
          InboxItem.validateTimestamp(readAt);
          if(reqString(result,'id')!=id){
            throw const FormatException('Invalid read receipt');
          }
        }on ApiException catch(error){
          if(error.status!=404)rethrow;
        }
        if(!_active||gen!=_generation)return;
      }
      await _reloadLoadedPages(gen,prior.unreadOnly);
    }catch(error){
      if(!_active||gen!=_generation)return;
      final retain=!_denied(error);
      if(!retain)_loadedPages=0;
      emit(InboxState(items:retain?prior.items:const [],cursor:retain?prior.cursor:null,
        unreadOnly:prior.unreadOnly,unreadCount:null,error:InvestorStrings().readStatusNotConfirmedRefresh(safeSupportReference(error))));
    }
  }

  Future<void> _reloadLoadedPages(int gen,bool unread) async {
    // Re-read every loaded page. A mark on this device must not keep an older
    // page's local unread marker after another device has already read it.
    final merged=<String,InboxItem>{};
    var before=null as String?;
    var loaded=0;
    var count='0';
    do{
      final page=InboxPage.fromJson(await api.notifications(before:before,unread:unread));
      if(!_active||gen!=_generation)return;
      var previous=before?.toLowerCase();
      for(final item in page.items){
        final key=item.id.toLowerCase();
        if(previous!=null&&key.compareTo(previous)>=0){
          throw const FormatException('Non-advancing notification page');
        }
        if(unread&&item.readAt!=null)throw const FormatException('Unexpected read item');
        if(merged.containsKey(item.id))throw const FormatException('Repeated notification');
        merged[item.id]=item;
        previous=key;
      }
      if(before!=null&&page.nextCursor!=null&&page.nextCursor!.toLowerCase().compareTo(before.toLowerCase())>=0){
        throw const FormatException('Non-advancing cursor');
      }
      before=page.nextCursor;
      count=page.unreadCount;
      loaded++;
    }while(loaded<_loadedPages&&before!=null);
    emit(InboxState(items:merged.values.toList(),cursor:before,unreadOnly:unread,unreadCount:count));
  }
}
