import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/evidence_upload.dart';
import '../../domain/registration.dart';
import '../../data/onboarding_repository.dart';
import 'onboarding_event.dart';
import 'onboarding_state.dart';

final class OnboardingBloc extends Bloc<OnboardingEvent,OnboardingState>{
  OnboardingBloc(this.repository,{required this.isCurrent}):super(const OnboardingState()){
    on<OnboardingEvent>(_handle);
  }
  final OnboardingRepository repository;
  final bool Function() isCurrent;
  bool _running=false;
  bool _live(Emitter<OnboardingState> emit)=>isCurrent()&&!emit.isDone;
  Future<void> _handle(OnboardingEvent event,Emitter<OnboardingState> emit)async{
    if(!isCurrent()||_running)return;
    if(state.requiresRefresh&&event is! OnboardingLoad)return;
    final old=state;
    if(event is OnboardingConsent){
      final docs=old.snapshot?.legal['items'];
      if(docs is! List||!docs.any((d)=>d is Map&&d['id']==event.id))return;
      final accepted={...old.accepted};
      if(event.accepted){accepted.add(event.id);}else{accepted.remove(event.id);}
      emit(OnboardingState(snapshot:old.snapshot,evidence:old.evidence,accepted:Set.unmodifiable(accepted),uploads:old.uploads));return;
    }
    _running=true;
    try{
      switch(event){
        case OnboardingUpload(): await _upload(event,emit);return;
        case OnboardingAcceptAgreement(): await _acceptAgreement(emit);return;
        case OnboardingSaveProgress(): await _saveProgress(event,emit);return;
        default: break;
      }
      emit(OnboardingState(snapshot:old.snapshot,busy:true,evidence:old.evidence,accepted:old.accepted,uploads:old.uploads));
      try{
        var snapshot=old.snapshot;
        var evidence={...old.evidence};
        var uploads={...old.uploads};
        var accepted={...old.accepted};
        switch(event){
          case OnboardingLoad():
            snapshot=await repository.load();accepted.clear();
            if(old.requiresRefresh){evidence.clear();uploads.clear();}
          case OnboardingCreate():
            await repository.create(event.type);snapshot=await repository.load();
          case OnboardingRecover():
            final item=snapshot!.recovered.singleWhere((e)=>e['documentVersionId']==event.versionId);
            final type=item['documentType'] as String;
            if(!const {'photo_id','proof_of_address'}.contains(type))throw StateError('Unsupported recovery');
            evidence[type]=ScannedEvidence.fromJson(type,item,filename:item['filename'] as String?);
          case OnboardingSubmitIdentity():
            final app=snapshot!.application('identity_kyc')!;
            await repository.submitIdentity(app,event.draft,evidence['photo_id']!,evidence['proof_of_address']!,snapshot.legal,accepted);
            snapshot=await repository.load();evidence.clear();uploads.clear();accepted.clear();
          case OnboardingSubmitTrader():
            final app=snapshot!.application('manager_registration')!;
            try{
              await repository.submitBroker(app,event.draft,evidence['trading_profile']!,acknowledged:event.acknowledged,type:event.type);
            }catch(_){
              // Never replay: the server version check rejects duplicates, and
              // only an authoritative re-read may show what happened.
              if(_live(emit))emit(OnboardingState(snapshot:old.snapshot,requiresRefresh:true,error:'submission_unconfirmed'));
              return;
            }
            snapshot=await repository.load();evidence.remove('trading_profile');uploads.remove('trading_profile');
          case OnboardingConsent()||OnboardingUpload()||OnboardingAcceptAgreement()||OnboardingSaveProgress(): break;
        }
        if(_live(emit))emit(OnboardingState(snapshot:snapshot,evidence:Map.unmodifiable(evidence),accepted:Set.unmodifiable(accepted),uploads:Map.unmodifiable(uploads)));
      }catch(_){
        if(_live(emit))emit(OnboardingState(snapshot:old.snapshot,requiresRefresh:true,error:'refresh_required'));
      }
    }finally{_running=false;}
  }

  /// DBR-014: per-type progress; a failed replacement keeps the previous clean
  /// version. Failures never force a refresh; retry is explicit.
  Future<void> _upload(OnboardingUpload event,Emitter<OnboardingState> emit)async{
    final uploads={...state.uploads}..[event.type]=EvidenceUploadStatus.uploading(event.filename);
    emit(state.copyWith(busy:true,uploads:Map.unmodifiable(uploads)));
    try{
      final evidence=await repository.upload(event.type,event.filename,event.bytes);
      if(!_live(emit))return;
      emit(state.copyWith(
        evidence:Map.unmodifiable({...state.evidence,event.type:evidence}),
        uploads:Map.unmodifiable({...state.uploads,event.type:EvidenceUploadStatus.clean(event.filename,evidence.versionId)})));
    }catch(error){
      if(!_live(emit))return;
      emit(state.copyWith(uploads:Map.unmodifiable({...state.uploads,
        event.type:EvidenceUploadStatus.failed(event.filename,evidenceFailureFor(error))})));
    }
  }

  Future<void> _acceptAgreement(Emitter<OnboardingState> emit)async{
    final snapshot=state.snapshot,agreement=snapshot?.agreement;
    if(snapshot==null||agreement==null)return;
    emit(state.copyWith(busy:true));
    try{
      final consent=await repository.acceptAgreement(agreement);
      if(_live(emit))emit(state.copyWith(snapshot:snapshot.withConsent(consent)));
    }catch(_){
      if(_live(emit))emit(OnboardingState(snapshot:snapshot,requiresRefresh:true,error:'agreement_failed'));
    }
  }

  Future<void> _saveProgress(OnboardingSaveProgress event,Emitter<OnboardingState> emit)async{
    final snapshot=state.snapshot,app=snapshot?.application('manager_registration');
    if(snapshot==null||app==null)return;
    emit(state.copyWith(busy:true,progressSaved:false));
    try{
      await repository.saveProgress(app,event.progress);
      if(_live(emit))emit(state.copyWith(snapshot:snapshot.withProgress(event.progress),progressSaved:true));
    }catch(_){
      if(_live(emit))emit(state.copyWith(error:'progress_not_saved',progressSaved:false));
    }
  }
}
