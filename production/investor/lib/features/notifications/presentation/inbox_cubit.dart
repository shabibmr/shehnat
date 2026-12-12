import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/api/support_reference.dart';
import 'package:shehnat_investor/models/json_read.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import '../data/inbox.dart';

final class InboxState {
  InboxState({List<InboxItem> items=const [],this.cursor,this.unreadCount='0',
    this.unreadOnly=false,this.loading=false,this.busy=false,this.error})
    : items=List.unmodifiable(items);
  final List<InboxItem> items;
  final String? cursor,error;
  final String unreadCount;
  final bool unreadOnly,loading,busy;
}

final class InboxCubit extends Cubit<InboxState> {
  InboxCubit(this.api,{required this.current}):super(InboxState(loading:true));
  final InvestorApi api;
  final bool Function() current;
  int _generation=0;
  bool _retired=false;
  bool get _active=>!_retired&&!isClosed&&current();
  @override
  Future<void> close(){_retired=true;_generation++;return super.close();}
  bool _denied(Object error)=>error is SessionRevoked ||
    (error is ApiException && (error.status==401||error.status==403));

  Future<void> refresh({bool? unread})=>_load(false,unread??state.unreadOnly);
  Future<void> more() async {
    if(state.loading||state.busy||state.cursor==null)return;
    await _load(true,state.unreadOnly);
  }

  Future<void> _load(bool more,bool unread) async {
    if(!_active)return;
    final prior=state;
    final gen=++_generation;
    final cursor=more?prior.cursor:null;
    emit(InboxState(items:more?prior.items:const [],cursor:cursor,unreadOnly:unread,
      unreadCount:more?prior.unreadCount:'0',loading:!more,busy:more));
    try{
      final page=InboxPage.fromJson(await api.notifications(before:cursor,unread:unread));
      if(!_active||gen!=_generation)return;
      if(cursor!=null&&page.nextCursor!=null&&page.nextCursor!.compareTo(cursor)>=0){
        throw const FormatException('Non-advancing cursor');
      }
      if(unread&&page.items.any((i)=>i.readAt!=null))throw const FormatException('Unexpected read item');
      final merged=<String,InboxItem>{if(more)for(final i in prior.items)i.id:i,for(final i in page.items)i.id:i};
      emit(InboxState(items:merged.values.toList(),cursor:page.nextCursor,unreadOnly:unread,unreadCount:page.unreadCount));
    }catch(error){
      if(!_active||gen!=_generation)return;
      final retain=more&&!_denied(error);
      emit(InboxState(items:retain?prior.items:const [],cursor:retain?cursor:null,
        unreadOnly:unread,unreadCount:retain?prior.unreadCount:'0',error:'Unable to load notifications. Try again.${safeSupportReference(error)}'));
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
      if(reqString(result,'id')!=id||DateTime.tryParse(readAt)==null){
        throw const FormatException('Invalid read receipt');
      }
      if(!_active||gen!=_generation)return;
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
        unreadCount:fresh.unreadCount));
    }catch(error){
      if(!_active||gen!=_generation)return;
      final retain=!_denied(error);
      emit(InboxState(items:retain?prior.items:const [],cursor:retain?prior.cursor:null,
        unreadOnly:prior.unreadOnly,unreadCount:retain?prior.unreadCount:'0',error:'Read status not confirmed. Refresh or retry.${safeSupportReference(error)}'));
    }
  }
}
