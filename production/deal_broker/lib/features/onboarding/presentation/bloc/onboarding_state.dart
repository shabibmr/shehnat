import '../../domain/registration.dart';
final class OnboardingState {
  const OnboardingState({this.snapshot,this.busy=false,this.requiresRefresh=false,this.error,
    this.evidence=const {},this.accepted=const {}});
  final OnboardingSnapshot? snapshot;
  final bool busy,requiresRefresh;
  final String? error;
  final Map<String,ScannedEvidence> evidence;
  final Set<String> accepted;
}
