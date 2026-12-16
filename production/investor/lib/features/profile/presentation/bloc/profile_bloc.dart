import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shehnat_investor/api/api_client.dart';
import '../../data/profile_repository.dart';
import 'profile_event.dart';
import 'profile_state.dart';

final class ProfileBloc extends Bloc<ProfileEvent,ProfileState> {
  ProfileBloc(this.repository,{required this.isCurrent}):super(const ProfileState()){
    on<ProfileEvent>(_handle,transformer:(events,mapper)=>events.asyncExpand(mapper));
  }
  final ProfileRepository repository;
  final bool Function() isCurrent;
  bool _queued=false;
  @override
  void add(ProfileEvent event){
    if(isClosed||_queued||!isCurrent()) return;
    _queued=true;
    super.add(event);
  }
  Future<void> _handle(ProfileEvent event,Emitter<ProfileState> emit) async {
    final before=state;
    try{
      if(!isCurrent())return;
      if(event is ProfileDisplayNameSaved){
        if(!before.canEdit)return;
        final name=event.displayName.trim();
        if(name.isEmpty||name.length>200){
          emit(ProfileState(snapshot:before.snapshot,message:InvestorStrings().enterADisplayNameOf));
          return;
        }
        emit(ProfileState(snapshot:before.snapshot,busy:true));
        if(!isCurrent())return;
        await repository.saveDisplayName(before.snapshot!,name);
        if(!isCurrent()||emit.isDone)return;
        final updated=await repository.load();
        if(isCurrent()&&!emit.isDone)emit(ProfileState(snapshot:updated,saved:true,message:InvestorStrings().displayNameUpdated));
      }else{
        emit(const ProfileState(busy:true));
        final data=await repository.load();
        if(isCurrent()&&!emit.isDone)emit(ProfileState(snapshot:data));
      }
    }catch(error){
      if(!isCurrent()||emit.isDone)return;
      final conflict=error is ApiException&&error.code=='stale_version';
      emit(ProfileState(requiresReload:true,message:conflict?
        'Your profile changed. Refresh and review the latest details before saving.':
        event is ProfileDisplayNameSaved?'Update could not be confirmed. Refresh before retrying.':
        'Unable to load profile. Refresh to retry.'));
    }finally{_queued=false;}
  }
}
