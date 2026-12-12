sealed class DiscoveryEvent {
  const DiscoveryEvent();
}
final class DiscoveryRefreshRequested extends DiscoveryEvent {
  const DiscoveryRefreshRequested();
}
final class DiscoveryFiltersChanged extends DiscoveryEvent {
  const DiscoveryFiltersChanged({required this.query,required this.category,required this.origin,required this.destination});
  final String query;
  final String? category,origin,destination;
}

final class DiscoveryMoreRequested extends DiscoveryEvent {
  const DiscoveryMoreRequested();
}
