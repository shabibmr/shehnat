import '../../domain/kyc_data.dart';

final class KycState {
  const KycState({this.snapshot,this.busy=false,this.error,this.evidence=const {},
    this.accepted=const {},this.confirmed=false,this.requiresReload=false,this.review});
  final KycSnapshot? snapshot;
  final bool busy,confirmed,requiresReload;
  final String? error;
  final Map<String,KycEvidence> evidence;
  final Set<String> accepted;
  final KycDraft? review;
}
