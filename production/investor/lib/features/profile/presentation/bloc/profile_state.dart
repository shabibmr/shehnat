import '../../data/profile_repository.dart';

final class ProfileState {
  const ProfileState({this.snapshot,this.busy=false,this.requiresReload=false,this.message,this.saved=false});
  final ProfileSnapshot? snapshot;
  final bool busy,requiresReload,saved;
  final String? message;
  bool get canEdit=>!busy&&!requiresReload&&snapshot?.canEdit==true;
}
