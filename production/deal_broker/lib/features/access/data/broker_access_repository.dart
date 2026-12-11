import '../../../core/data/api_client.dart';
import '../domain/access_repository.dart';

/// Reads the existing manager profile route. Not a substitute for server
/// authorization. Authentication must provide a current session-bound client.
class BrokerAccessRepository implements AccessRepository {
  const BrokerAccessRepository(this.api);
  final BrokerApiClient api;

  @override
  Future<BrokerAccess> currentAccess() async {
    final account = await api.get('/api/v1/me');
    final id = account['id'];
    final partyId = account['partyId'];
    if (account['accountType'] != 'customer' ||
        id is! String || id.trim().isEmpty ||
        partyId is! String || partyId.trim().isEmpty) {
      return BrokerAccess.locked;
    }
    final result = await api.get('/api/v1/me/manager-profile');
    return result['role'] == 'active' && result['profile'] is Map
        ? BrokerAccess.approved
        : BrokerAccess.locked;
  }
}
