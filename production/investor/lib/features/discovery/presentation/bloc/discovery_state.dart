import '../../data/discovery_repository.dart';

final class DiscoveryState {
  const DiscoveryState({
    this.filters = allOpportunities,
    this.options,
    this.data,
    this.loading = true,
    this.failed = false,
    this.loadingMore = false,
    this.pageFailed = false,
    this.refreshFailed = false,
    this.forbidden = false,
  });

  final DiscoveryFilters filters;
  final DiscoveryOptions? options;
  final DiscoveryData? data;
  final bool loading, failed, loadingMore, pageFailed, refreshFailed, forbidden;
}
