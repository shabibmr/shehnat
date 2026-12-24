import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shehnat_investor/api/api_client.dart';
import '../../data/kyc_repository.dart';
import '../../domain/kyc_data.dart';
import 'kyc_event.dart';
import 'kyc_state.dart';

final class KycBloc extends Bloc<KycEvent,KycState> {
  KycBloc(this.repository,{required this.isCurrent}) : super(const KycState()) {
    on<KycEvent>(_handle,transformer:(events,mapper)=>events.asyncExpand(mapper));
  }
  final KycRepository repository;
  final bool Function() isCurrent;
  bool _queued=false;
  @override
  void add(KycEvent event) {
    if(isClosed||_queued||!isCurrent()) return;
    // Late picker/recovery events cannot replace the evidence behind a review
    // or mutate a confirmed application while its snapshot is still a draft.
    if ((event is KycUpload || event is KycRecover || event is KycReviewRequested) &&
        (state.review != null || state.confirmed || state.requiresReload)) {
      return;
    }
    if(event is! KycConsentChanged) _queued=true;
    super.add(event);
  }
  Future<void> _handle(KycEvent event,Emitter<KycState> emit) async {
    final before=state;
    try {
      if(!isCurrent()) return;
      if(event is KycConsentChanged) {
        if(before.snapshot?.application?.canSubmit!=true||before.snapshot?.legal.ready!=true||before.requiresReload||before.confirmed||before.review!=null) return;
        if(!before.snapshot!.legal.items.any((d)=>d.id==event.id)) return;
        final accepted={...before.accepted};
        if(event.accepted){accepted.add(event.id);}else{accepted.remove(event.id);}
        emit(KycState(snapshot:before.snapshot,evidence:before.evidence,accepted:Set.unmodifiable(accepted)));
        return;
      }
      emit(KycState(snapshot:before.snapshot,busy:true,evidence:before.evidence,accepted:before.accepted,
        requiresReload:before.requiresReload,confirmed:before.confirmed));
      switch(event) {
        case KycLoad():
          final data=await repository.load();
          if(isCurrent()) {
            if(before.confirmed) {
              final acknowledged=before.snapshot!.application!;
              final matches=data.applications.where((a)=>a.id==acknowledged.id).toList();
              // A read behind a validated submission receipt cannot reopen
              // the old draft. A genuinely newer correction may be edited.
              if(matches.length!=1 || matches.single.version<=acknowledged.version ||
                  (matches.single.version==acknowledged.version+1 && matches.single.canSubmit)) {
                throw StateError('Application read behind acknowledged submission');
              }
            }
            final sameDraft=data.application?.id==before.snapshot?.application?.id &&
              data.application?.version==before.snapshot?.application?.version &&
              data.application?.canSubmit==true;
            // A recovered version must still belong to the same document type.
            // Duplicate identities are ambiguous and cannot retain a selection.
            final recovered=data.recovered;
            emit(KycState(snapshot:data,evidence:sameDraft?Map.unmodifiable({
              for(final entry in before.evidence.entries)
                if(recovered.where((e)=>e.versionId==entry.value.versionId).length==1 &&
                    recovered.any((e)=>e.versionId==entry.value.versionId && e.type==entry.key))
                  entry.key:recovered.singleWhere((e)=>e.versionId==entry.value.versionId)
            }):const {}));
          }
        case KycCreate():
          if(before.snapshot==null||before.snapshot!.application!=null||before.requiresReload) {
            if(isCurrent()) emit(before);
            return;
          }
          final data=await repository.create();
          if(isCurrent()) emit(KycState(snapshot:data));
        case KycUpload(:final type,:final filename,:final bytes):
          if(before.snapshot?.application?.canSubmit!=true||before.requiresReload) {
            if(isCurrent()) emit(before);
            return;
          }
          final uploaded=await repository.upload(type,filename,bytes);
          if(isCurrent()) {
            emit(KycState(snapshot:before.snapshot,accepted:before.accepted,
              evidence:Map.unmodifiable({...before.evidence,type:uploaded})));
          }
        case KycRecover(:final versionId):
          final snapshot=before.snapshot;
          if(snapshot==null||snapshot.application?.canSubmit!=true||before.requiresReload||before.confirmed) {
            emit(before);
            return;
          }
          final matches=snapshot.recovered.where((e)=>e.versionId==versionId).toList();
          if(matches.length!=1) {
            emit(before);
            return;
          }
          final selected=matches.single;
          emit(KycState(snapshot:snapshot,accepted:before.accepted,
            evidence:Map.unmodifiable({...before.evidence,selected.type:selected})));
        case KycReviewRequested(:final draft):
          if(before.snapshot==null||before.requiresReload||before.confirmed) {
            emit(before);
            return;
          }
          final frozen=KycDraft(Map.unmodifiable(draft.fields),draft.nationality,draft.residence,draft.idType);
          try {
            frozen.payload(before.snapshot!,before.evidence,before.accepted);
            emit(KycState(snapshot:before.snapshot,evidence:before.evidence,accepted:before.accepted,review:frozen));
          } on StateError catch(e) {
            emit(KycState(snapshot:before.snapshot,evidence:before.evidence,accepted:before.accepted,error:e.message.toString()));
          }
        case KycReviewCancelled():
          emit(KycState(snapshot:before.snapshot,evidence:before.evidence,accepted:before.accepted,
            requiresReload:before.requiresReload,confirmed:before.confirmed));
        case KycSubmit():
          final reviewed=before.review;
          if(reviewed==null||before.snapshot==null||before.requiresReload||before.confirmed) {
            if(isCurrent()) emit(before);
            return;
          }
          final Map<String,dynamic> body;
          try { body=reviewed.payload(before.snapshot!,before.evidence,before.accepted); }
          on StateError catch(e) {
            emit(KycState(snapshot:before.snapshot,evidence:before.evidence,accepted:before.accepted,error:e.message.toString()));
            return;
          }
          if(!isCurrent()) return;
          await repository.submit(before.snapshot!.application!.id,body);
          if(isCurrent()) emit(KycState(snapshot:before.snapshot,confirmed:true));
        case KycConsentChanged(): return;
      }
    } catch(error) {
      if(!isCurrent()||emit.isDone) return;
      final code=error is ApiException?error.code:'';
      // The server saved nothing, so the date can be corrected and resent
      // with the same files and consents.
      final expiryRefused=event is KycSubmit&&error is ApiException&&
        const {(422,'id_expired'),(400,'invalid_id_expiry_date')}.contains((error.status,error.code));
      if(expiryRefused) {
        emit(KycState(snapshot:before.snapshot,evidence:before.evidence,accepted:before.accepted,
          error:code=='id_expired'?const InvestorStrings().thisIdHasExpired:const InvestorStrings().enterTheIdExpiryDate));
        return;
      }
      final reload=event is KycLoad||event is KycSubmit||event is KycCreate||event is KycUpload||before.requiresReload;
      emit(KycState(snapshot:before.snapshot,evidence:before.evidence,
        accepted:reload?const {}:before.accepted,requiresReload:reload,confirmed:before.confirmed,
        error:code=='legal_version_changed'?const InvestorStrings().legalDocumentsChangedRefreshAnd:
        event is KycSubmit?const InvestorStrings().submissionCouldNotBeConfirmed:
        event is KycUpload?const InvestorStrings().uploadWasNotConfirmedRefresh:
        const InvestorStrings().unableToLoadOrCreate));
    } finally { if(event is! KycConsentChanged) _queued=false; }
  }
}
