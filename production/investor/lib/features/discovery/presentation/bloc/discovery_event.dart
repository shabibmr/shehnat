import '../../data/discovery_repository.dart';

sealed class DiscoveryEvent {
  const DiscoveryEvent();
}

final class DiscoveryRefreshRequested extends DiscoveryEvent {
  const DiscoveryRefreshRequested({this.silent = false});
  final bool silent;
}

final class DiscoveryFiltersChanged extends DiscoveryEvent {
  const DiscoveryFiltersChanged(this.filters);

  final DiscoveryFilters filters;
}

final class DiscoveryMoreRequested extends DiscoveryEvent {
  const DiscoveryMoreRequested();
}
