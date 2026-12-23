import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/registration.dart';
import '../../data/onboarding_repository.dart';
import '../../../../core/data/api_client.dart';
import 'onboarding_event.dart';
import 'onboarding_state.dart';

final class OnboardingBloc extends Bloc<OnboardingEvent,OnboardingState>{
  OnboardingBloc(this.repository,{required this.isCurrent}):super(const OnboardingState()){
    on<OnboardingEvent>(_handle);
  }
  final OnboardingRepository repository;
  final bool Function() isCurrent;
  bool _running=false;
  Future<void> _handle(OnboardingEvent event,Emitter<OnboardingState> emit)async{
    if(!isCurrent()||_running)return;
    if(state.requiresRefresh&&event is! OnboardingLoad)return;
    final old=state;
    if(event is OnboardingConsent){
      final docs=old.snapshot?.legal['items'];
      if(docs is! List||!docs.any((d)=>d is Map&&d['id']==event.id))return;
      final accepted={...old.accepted};
      if(event.accepted){accepted.add(event.id);}else{accepted.remove(event.id);}
      emit(OnboardingState(snapshot:old.snapshot,evidence:old.evidence,accepted:Set.unmodifiable(accepted)));return;
    }
    _running=true;
    emit(OnboardingState(snapshot:old.snapshot,busy:true,evidence:old.evidence,accepted:old.accepted));
    try{
      var snapshot=old.snapshot;
      var evidence={...old.evidence};
      var accepted={...old.accepted};
      switch(event){
        case OnboardingLoad():
          snapshot=await repository.load();accepted.clear();
          if(old.requiresRefresh)evidence.clear();
        case OnboardingCreate():
          await repository.create(event.type);snapshot=await repository.load();
        case OnboardingUpload():
          evidence.remove(event.type);
          evidence[event.type]=await repository.upload(event.type,event.filename,event.bytes);
        case OnboardingRecover():
          final item=snapshot!.recovered.singleWhere((e)=>e['documentVersionId']==event.versionId);
          final type=item['documentType'] as String;
          if(!const {'photo_id','proof_of_address'}.contains(type))throw StateError('Unsupported recovery');
          evidence[type]=ScannedEvidence.fromJson(type,item);
        case OnboardingSubmitIdentity():
          final app=snapshot!.application('identity_kyc')!;
          await repository.submitIdentity(app,event.draft,evidence['photo_id']!,evidence['proof_of_address']!,snapshot.legal,accepted);
          snapshot=await repository.load();evidence.clear();accepted.clear();
        case OnboardingSubmitTrader():
          final app=snapshot!.application('manager_registration')!;
          await repository.submitBroker(app,event.draft,evidence['trading_profile']!,acknowledged:event.acknowledged);
          snapshot=await repository.load();evidence.clear();
        case OnboardingConsent(): break;
      }
      if(isCurrent()&&!emit.isDone)emit(OnboardingState(snapshot:snapshot,evidence:Map.unmodifiable(evidence),accepted:Set.unmodifiable(accepted)));
    }on ApiFailure catch(e){
      if(isCurrent()&&!emit.isDone){
        // The server refused the expiry date and saved nothing, so the form can be corrected and resent.
        emit(const {(422,'id_expired'),(400,'invalid_id_expiry_date')}.contains((e.status,e.code))
          ?OnboardingState(snapshot:old.snapshot,evidence:old.evidence,accepted:old.accepted,error:e.code)
          :OnboardingState(snapshot:old.snapshot,requiresRefresh:true,error:'refresh_required'));
      }
    }catch(_){
      if(isCurrent()&&!emit.isDone)emit(OnboardingState(snapshot:old.snapshot,requiresRefresh:true,error:'refresh_required'));
    }finally{_running=false;}
  }
}
