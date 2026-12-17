import '../../../core/data/api_client.dart';
import '../domain/access_repository.dart';
import '../domain/account_access.dart';

export '../domain/account_access.dart' show AccountAccess;

/// Single account eligibility policy shared by identity and legacy access adapter.
/// Reads own-account resources only; the decision itself is [decideAccountAccess].
Future<AccountAccess> resolveAccountAccess(BrokerApiClient api)async{
  final Map<String,dynamic> account;
  try{account=await api.get('/api/v1/me');}
  on ApiFailure catch(e){
    if(e.status!=403||e.code!='account_not_active')rethrow;
    final eligible=await api.get('/api/v1/auth/registration-eligibility');
    return eligible['eligible']==true?AccountAccess.registrationRequired:AccountAccess.locked;
  }
  if(account['accountType']!='customer'||account['id'] is! String||
    (account['id'] as String).trim().isEmpty||account['partyId'] is! String||
    (account['partyId'] as String).trim().isEmpty){
    return AccountAccess.locked;
  }
  final party=await api.get('/api/v1/me/party');
  final profile=await api.get('/api/v1/me/manager-profile');
  List<Object?>? applications;
  if(parseBrokerRole(profile['role'])==BrokerRoleStatus.none&&party['status']=='active'){
    final items=(await api.get('/api/v1/me/applications'))['items'];
    applications=items is List?List<Object?>.unmodifiable(items):null;
  }
  return decideAccountAccess(AccountFacts(account:account,party:party,
    managerProfile:profile,applications:applications));
}
class BrokerAccessRepository implements AccessRepository{
  const BrokerAccessRepository(this.api);
  final BrokerApiClient api;
  bool get isCurrent => api.session.isCurrent;
  Future<Map<String,dynamic>> approvedProfile() async {
    if(await resolveAccountAccess(api)!=AccountAccess.approved) {
      throw StateError('Approved access required');
    }
    final result=await api.get('/api/v1/me/manager-profile');
    final profile=result['profile'];
    if(!isCurrent||result['role']!='active'||profile is! Map<String,dynamic>||
        profile['trading_name'] is! String||(profile['trading_name'] as String).trim().isEmpty) {
      throw StateError('Approved profile unavailable');
    }
    if(await resolveAccountAccess(api)!=AccountAccess.approved||!isCurrent) {
      throw StateError('Approved access changed');
    }
    return Map.unmodifiable(profile);
  }
  @override Future<BrokerAccess> currentAccess()async=>
    await resolveAccountAccess(api)==AccountAccess.approved?BrokerAccess.approved:BrokerAccess.locked;
}
