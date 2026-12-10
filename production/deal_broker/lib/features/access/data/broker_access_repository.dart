import '../../../core/data/api_client.dart';
import '../domain/access_repository.dart';

/// Reads the existing manager profile route. Not a substitute for server
/// authorization. Authentication must provide a current session-bound client.
class BrokerAccessRepository implements AccessRepository {
  const BrokerAccessRepository(this.api);
  final BrokerApiClient api;

  @override
  Future<BrokerAccess> currentAccess() async {
    final result = await api.get('/api/v1/me/manager-profile');
    return result['role'] == 'active' && result['profile'] is Map
        ? BrokerAccess.approved
        : BrokerAccess.locked;
  }
}
