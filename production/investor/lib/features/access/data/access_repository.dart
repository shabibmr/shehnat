import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/models/records.dart';
import '../presentation/bloc/access_state.dart';

final class AccessRepository {
  AccessRepository(this.api,this.accountId);
  final InvestorApi api;
  final String accountId;
  Future<AccessReady> load() async {
    final results=await Future.wait([api.me(),api.party()]);
    final account=Account.fromJson(results[0]);
    final party=Party.fromJson(results[1]);
    if(account.id!=accountId||account.accountType!='customer'||account.partyId!=party.id) {
      throw StateError('Account mismatch');
    }
    return AccessReady(account,party);
  }
}
