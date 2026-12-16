enum BrokerAccess { locked, approved }

abstract interface class AccessRepository {
  Future<BrokerAccess> currentAccess();
}

class LockedAccessRepository implements AccessRepository {
  const LockedAccessRepository();
  @override
  Future<BrokerAccess> currentAccess() async => BrokerAccess.locked;
}
