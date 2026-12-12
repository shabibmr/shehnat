import '../../../core/data/api_client.dart';
import '../domain/listings.dart';

typedef ListingPost = Future<ListingJson> Function(String path, ListingJson body);
typedef ListingPut = Future<ListingJson> Function(String path, ListingJson body);

/// Write methods are injected from the authenticated transport workstream.
final class ListingsRepository {
  const ListingsRepository(this.api, {required this.post, required this.put,this.allowWrites=true,this.allowCreate=true,this.allowPlanSave=true});
  final bool allowWrites,allowCreate,allowPlanSave;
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
  bool get isCurrent=>api.session.isCurrent;
  Future<bool> canWrite()async{
    if(!allowWrites||!isCurrent)return false;
    final a=await api.get('/api/v1/me');
    final p=await api.get('/api/v1/me/party');
    final m=await profile();
    return isCurrent&&a['accountType']=='customer'&&a['partyId'] is String&&a['partyId']==p['id']&&
      p['status']=='active'&&p['kyc_status']=='approved'&&m['role']=='active'&&m['profile'] is Map&&
      a['permissions'] is List&&(a['permissions'] as List).contains('listing.create');
  }
  Future<ListingEditorSnapshot> editor(String id)async{
    final d=await detail(id);
    final countriesResult=await countries(),categoriesResult=await categories();
    return ListingEditorSnapshot(d,countriesResult,categoriesResult,await canWrite());
  }
  Future<OwnedListing> createDraft() async {
    if(!allowCreate)throw StateError('Draft creation unavailable');
    if(!await canWrite())throw StateError('Listing permission required');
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
    if(!allowPlanSave)throw StateError('Use the complete planning workflow');
    if (!draft.canEdit || completePlan['version'] != draft.version) {
      throw StateError('Draft is not editable or version differs');
    }
    if(!await canWrite())throw StateError('Listing permission required');
    final fresh=await detail(draft.id);
    if(!fresh.listing.canEdit||fresh.listing.version!=draft.version)throw const ListingConflict();
    final ListingJson result;
    try{result=await put('/api/v1/me/listings/${draft.id}/plan', completePlan);}
    on ApiFailure catch(e){if(e.status==409)throw const ListingConflict();rethrow;}
    if (result['id'] != draft.id || result['version'] != draft.version + 1) {
      throw StateError('Plan save not confirmed; reload before retrying');
    }
    final confirmed=await detail(draft.id);
    if(confirmed.listing.version!=draft.version+1||!confirmed.listing.canEdit)throw const ListingConflict();
    return confirmed;
  }

  Future<ListingJson> lifecycle(String id)async{
    final r=await api.get('/api/v1/me/listings/${listingUuid(id)}/lifecycle');
    if(r['id']!=id)throw StateError('Listing mismatch');
    return r;
  }
  Future<ListingJson> profile() => api.get('/api/v1/me/manager-profile');
  Future<ListingJson> applications() => api.get('/api/v1/me/applications');
}
