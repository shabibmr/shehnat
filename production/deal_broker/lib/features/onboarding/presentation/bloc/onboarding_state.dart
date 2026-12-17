import '../../domain/evidence_upload.dart';
import '../../domain/registration.dart';
final class OnboardingState {
  const OnboardingState({this.snapshot,this.busy=false,this.requiresRefresh=false,this.error,
    this.evidence=const {},this.accepted=const {},this.uploads=const {},this.progressSaved=false});
  final OnboardingSnapshot? snapshot;
  final bool busy,requiresRefresh;
  /// Sanitized code: refresh_required, submission_unconfirmed, agreement_failed, progress_not_saved.
  final String? error;
  final Map<String,ScannedEvidence> evidence;
  final Set<String> accepted;
  /// Per evidence type upload status (uploading/scanning, clean, failed).
  final Map<String,EvidenceUploadStatus> uploads;
  final bool progressSaved;
  OnboardingState copyWith({OnboardingSnapshot? snapshot,bool? busy,Map<String,ScannedEvidence>? evidence,
    Map<String,EvidenceUploadStatus>? uploads,String? error,bool? progressSaved})=>OnboardingState(
    snapshot:snapshot??this.snapshot,busy:busy??false,requiresRefresh:requiresRefresh,error:error,
    evidence:evidence??this.evidence,accepted:accepted,uploads:uploads??this.uploads,
    progressSaved:progressSaved??this.progressSaved);
}
