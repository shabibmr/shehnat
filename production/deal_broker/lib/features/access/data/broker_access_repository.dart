import '../../../core/data/api_client.dart';
import '../domain/access_repository.dart';

enum AccountAccess { registrationRequired, onboarding, approved, locked }

/// Single account eligibility policy shared by identity and legacy access adapter.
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
  if(party['id']!=account['partyId']||party['status']!='active')return AccountAccess.locked;
  final profile=await api.get('/api/v1/me/manager-profile');
  if(profile['role']=='suspended'||profile['role']=='revoked')return AccountAccess.locked;
  final permissions=account['permissions'];
  return party['kyc_status']=='approved'&&profile['role']=='active'&&profile['profile'] is Map&&
    permissions is List&&permissions.contains('listing.create')?AccountAccess.approved:AccountAccess.onboarding;
}
class BrokerAccessRepository implements AccessRepository{
  const BrokerAccessRepository(this.api);
  final BrokerApiClient api;
  @override Future<BrokerAccess> currentAccess()async=>
    await resolveAccountAccess(api)==AccountAccess.approved?BrokerAccess.approved:BrokerAccess.locked;
}
