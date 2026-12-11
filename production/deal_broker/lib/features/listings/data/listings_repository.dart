import '../../../core/data/api_client.dart';
import '../domain/listings.dart';

typedef ListingPost = Future<ListingJson> Function(String path, ListingJson body);
typedef ListingPut = Future<ListingJson> Function(String path, ListingJson body);

/// Write methods are injected from the authenticated transport workstream.
final class ListingsRepository {
  const ListingsRepository(this.api, {required this.post, required this.put});
  final BrokerApiClient api;
  final ListingPost post;
  final ListingPut put;

  Future<ListingsSnapshot> load() async {
    final result = await api.get('/api/v1/me/listings');
    return ListingsSnapshot((result['items'] as List).map((v) =>
        OwnedListing.fromJson(Map<String, dynamic>.from(v as Map))).toList(),
        loadedAt: DateTime.now());
  }
  Future<ListingDetail> detail(String id) async {
    final result = ListingDetail.fromJson(await api.get('/api/v1/me/listings/${listingUuid(id)}'));
    if (result.listing.id != id) throw StateError('Unexpected listing');
    return result;
  }
  Future<OwnedListing> createDraft() async {
    // No automatic replay: the backend does not expose an idempotency key here.
    final draft = OwnedListing.fromJson(await post('/api/v1/me/listings', {}));
    if (!draft.canEdit) throw StateError('Unexpected draft response');
    return draft;
  }
  Future<List<ListingOption>> countries() => _options('/api/v1/meta/countries');
  Future<List<ListingOption>> categories() => _options('/api/v1/meta/categories');
  Future<List<ListingOption>> _options(String path) async {
    final result = await api.get(path);
    return (result['items'] as List).map((v) =>
        ListingOption.fromJson(Map<String, dynamic>.from(v as Map))).toList();
  }

  /// Group 04 supplies a complete validated plan. A partial plan cannot be
  /// persisted. Retain the caller's original version to detect stale edits.
  Future<ListingDetail> savePlan(OwnedListing draft, ListingJson completePlan) async {
    if (!draft.canEdit || completePlan['version'] != draft.version) {
      throw StateError('Draft is not editable or version differs');
    }
    final result = await put('/api/v1/me/listings/${draft.id}/plan', completePlan);
    if (result['id'] != draft.id || result['version'] != draft.version + 1) {
      throw StateError('Plan save not confirmed; reload before retrying');
    }
    return detail(draft.id);
  }

  Future<ListingJson> profile() => api.get('/api/v1/me/manager-profile');
  Future<ListingJson> applications() => api.get('/api/v1/me/applications');
}
