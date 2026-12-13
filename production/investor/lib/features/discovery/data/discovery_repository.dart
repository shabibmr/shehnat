import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/models/json_read.dart';
import 'package:shehnat_investor/models/records.dart';

typedef DiscoveryFilters = ({
  String query,
  String? category,
  String? origin,
  String? destination,
});

const DiscoveryFilters allOpportunities = (
  query: '',
  category: null,
  origin: null,
  destination: null,
);

final class DiscoveryOptions {
  DiscoveryOptions(
    Map<String, String> categories,
    Map<String, String> countries,
  ) : categories = Map.unmodifiable(categories),
      countries = Map.unmodifiable(countries);

  final Map<String, String> categories;
  final Map<String, String> countries;

  DiscoveryFilters available(DiscoveryFilters filters) => (
    query: filters.query,
    category: categories.containsKey(filters.category)
        ? filters.category
        : null,
    origin: countries.containsKey(filters.origin) ? filters.origin : null,
    destination: countries.containsKey(filters.destination)
        ? filters.destination
        : null,
  );
}

final class DiscoveryData {
  DiscoveryData(
    List<ListingSummary> listings, {
    required this.filters,
    required this.options,
    required this.hasMore,
  }) : listings = List.unmodifiable(listings);

  final DiscoveryFilters filters;
  final DiscoveryOptions options;
  final bool hasMore;
  final List<ListingSummary> listings;

  int get nextOffset => listings.length;
}

final class DiscoveryRepository {
  DiscoveryRepository(this.api);
  final InvestorApi api;

  Future<DiscoveryData> load({
    DiscoveryFilters filters = allOpportunities,
    DiscoveryOptions? cachedOptions,
  }) async {
    final options = cachedOptions ?? await _loadOptions();
    final available = options.available(filters);
    final (rows, more) = await _page(available, 0);
    return DiscoveryData(
      rows,
      filters: available,
      options: options,
      hasMore: more,
    );
  }

  Future<DiscoveryOptions> _loadOptions() async {
    final result = await Future.wait([api.categories(), api.countries()]);
    Map<String, String> names(Map<String, dynamic> json) => {
      for (final item in json['items'] as List)
        if (item is Map && item['id'] is String && item['name'] is String)
          item['id'] as String: item['name'] as String,
    };
    return DiscoveryOptions(names(result[0]), names(result[1]));
  }

  Future<DiscoveryData> loadMore(DiscoveryData current) async {
    if (!current.hasMore) return current;
    if (current.nextOffset > 100000) {
      throw const FormatException('Discovery page limit exceeded');
    }
    final (rows, more) = await _page(current.filters, current.nextOffset);
    final ids = current.listings.map((row) => row.id.toLowerCase()).toSet();
    if (rows.isEmpty || rows.any((row) => ids.contains(row.id.toLowerCase()))) {
      throw ApiException(409, 'discovery_page_changed');
    }
    return DiscoveryData(
      [...current.listings, ...rows],
      filters: current.filters,
      options: current.options,
      hasMore: more,
    );
  }

  Future<(List<ListingSummary>, bool)> _page(
    DiscoveryFilters filters,
    int offset,
  ) async {
    final json = await api.listings(
      offset: offset,
      query: filters.query,
      categoryId: filters.category,
      originCountryId: filters.origin,
      destinationCountryId: filters.destination,
    );
    final rows = ListingSummary.listFromJson(json);
    final more = reqBool(json, 'hasMore');
    // Match the merged /listings exact category and country predicates.
    // Free-text matching remains server-owned (it includes metadata names).
    bool matches(String? selected, String actual) =>
        selected == null || selected.toLowerCase() == actual.toLowerCase();
    if (rows.length > 100 ||
        (more && rows.isEmpty) ||
        rows.map((row) => row.id.toLowerCase()).toSet().length != rows.length ||
        rows.any((row) => row.id.isEmpty ||
            !matches(filters.category, row.categoryId) ||
            !matches(filters.origin, row.originCountryId) ||
            !matches(filters.destination, row.destinationCountryId))) {
      // Invalidate previous results on continuation instead of retaining an
      // internally inconsistent collection under the selected filters.
      throw ApiException(409, 'discovery_page_changed');
    }
    return (rows, more);
  }
}
