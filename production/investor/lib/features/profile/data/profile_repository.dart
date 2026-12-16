import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/models/records.dart';

final class ProfileSnapshot {
  ProfileSnapshot(this.account,this.party,Map<String,dynamic> identity,Map<String,String> countries)
    : identity=Map.unmodifiable(identity),countries=Map.unmodifiable(countries);
  final Account account;
  final Party party;
  final Map<String,dynamic> identity;
  final Map<String,String> countries;
  String? countryName(Object? id)=>id is String&&id.isNotEmpty?(countries[id]??const InvestorStrings().countryNameUnavailable):null;
  bool get canEdit => account.accountType=='customer' && account.partyId==party.id &&
    party.status=='active' && account.permissions.contains('profile.own');
}

final class ProfileRepository {
  ProfileRepository(this.api,this.accountId);
  final InvestorApi api;
  final String accountId;
  Future<ProfileSnapshot> load() async {
    final result=await Future.wait([api.me(),api.party(),api.kycProfile(),api.countries()]);
    final account=Account.fromJson(result[0]);
    final party=Party.fromJson(result[1]);
    if(account.id!=accountId||account.accountType!='customer'||account.partyId!=party.id||
       !account.permissions.contains('profile.own')) {
      throw StateError('Profile access denied');
    }
    // The profile and party are two reads of the same versioned record.
    if(result[2]['version']!=party.version) throw StateError('Profile changed during read');
    final countries=<String,String>{};
    for(final item in result[3]['items'] as List){
      if(item is Map&&item['id'] is String&&item['name'] is String){
        countries[item['id'] as String]=item['name'] as String;
      }
    }
    return ProfileSnapshot(account,party,result[2],countries);
  }
  Future<void> saveDisplayName(ProfileSnapshot current,String name) async {
    final value=name.trim();
    if(!current.canEdit||current.account.id!=accountId||value.isEmpty||value.length>200||
       current.party.version<1) {
      throw ArgumentError('Invalid profile update');
    }
    final result=await api.updateDisplayName(displayName:value,version:current.party.version);
    if(result['id']!=current.party.id||result['display_name']!=value||
       result['version']!=current.party.version+1) {
      throw StateError('Unconfirmed profile update');
    }
  }
}
