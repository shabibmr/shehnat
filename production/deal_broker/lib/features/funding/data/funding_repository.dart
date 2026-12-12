import '../../../core/data/api_client.dart';
import '../domain/funding.dart';

typedef FundingPost = Future<FundingJson> Function(String path, FundingJson body,
    {String? idempotencyKey});

/// Implement using an actor-scoped durable store during integration.
/// Reserve must atomically return the existing intent or save the new one.
/// No in-memory fallback is provided for production money movement.
abstract interface class DepositIntentStore {
  Future<DepositIntent?> pending(String actorId, String listingId);
  Future<DepositIntent> reserve(DepositIntent intent);
  Future<void> confirm(DepositIntent intent, DepositReceipt receipt);
  Future<ConfirmedDeposit?> confirmed(String actorId,String listingId);
}

final class FundingRepository {
  const FundingRepository(this.api, this.post,
      {required this.actorId, required this.store, required this.newKey,this.allowWrites=false});
  final bool allowWrites;
  final BrokerApiClient api;
  final FundingPost post;
  final String actorId;
  final DepositIntentStore store;
  final String Function() newKey;

  bool get isCurrent=>api.session.isCurrent;
  Future<void> requireActor()async{
    final a=await api.get('/api/v1/me');
    if(!isCurrent||a['id']!=fundingId(actorId)||a['accountType']!='customer')throw StateError('Actor changed');
  }
  Future<void> requireWriter()async{
    if(!allowWrites)throw StateError('Deposit execution disabled');
    await requireManager();
  }
  Future<void> requireManager()async{
    await requireActor();
    final a=await api.get('/api/v1/me'),p=await api.get('/api/v1/me/party'),m=await api.get('/api/v1/me/manager-profile');
    if(!isCurrent||a['id']!=actorId||a['partyId'] is! String||a['partyId']!=p['id']||p['status']!='active'||p['kyc_status']!='approved'||
      m['role']!='active'||m['profile'] is! Map||a['permissions'] is! List||!(a['permissions'] as List).contains('listing.create')) { throw StateError('Manager permission required'); }
  }
  Future<FundingSnapshot> load(String id) async {
    await requireManager();
    fundingId(id);
    final detail = await api.get('/api/v1/me/listings/$id');
    final lifecycle = await api.get('/api/v1/me/listings/$id/lifecycle');
    final progress = FundingProgress.fromJson(await api.get('/api/v1/listings/$id/funding'));
    FundingWallet? wallet;
    try {
      wallet = FundingWallet.fromJson(await api.get('/api/v1/me/wallet'));
    } on ApiFailure catch (e) {
      if (e.status != 409) rethrow; // Unprovisioned wallet: read only.
    }
    final latest=await api.get('/api/v1/me/listings/$id');
    final first=detail['listing'] as Map,last=latest['listing'] as Map;
    final plan=latest['plan'];
    if(!isCurrent||plan is! Map||plan['id']!=last['approved_version_id']||fundingCents(plan['funding_target_cents'])!=progress.target||first['id']!=id||last['id']!=id||progress.id!=id||first['version']!=last['version']||first['status']!=last['status']||
      first['approved_version_id']!=last['approved_version_id']) { throw StateError('Listing changed during refresh'); }
    await requireManager();
    if(!isCurrent)throw StateError('Session changed');
    return FundingSnapshot(progress, wallet, lifecycle, latest, loadedAt: DateTime.now());
  }

  Future<DepositIntent?> pending(String listingId)async{
    await requireActor();return store.pending(fundingId(actorId),fundingId(listingId));
  }
  Future<ConfirmedDeposit?> confirmed(String listingId)async{
    await requireActor();return store.confirmed(fundingId(actorId),fundingId(listingId));
  }

  Future<DepositReceipt> pay(FundingSnapshot reviewed) async {
    await requireWriter();
    final id = reviewed.progress.id;
    if(await confirmed(id)!=null)throw StateError('Deposit already recorded');
    if (await pending(id) != null) throw StateError('Existing deposit requires reconciliation');
    final fresh = await load(id);
    if (!fresh.canDeposit(DateTime.now()) || fresh.version != reviewed.version ||
        fresh.approvedVersionId != reviewed.approvedVersionId ||
        fresh.progress.deposit != reviewed.progress.deposit) {
      throw StateError('Deposit changed; review current terms');
    }
    final proposed = DepositIntent(actorId: fundingId(actorId), listingId: id,
      approvedVersionId: fresh.approvedVersionId, version: fresh.version,
      amountCents: fresh.progress.deposit.toString(), key: newKey());
    final intent = await store.reserve(proposed);
    if (intent.actorId != actorId || intent.listingId != id ||
        intent.approvedVersionId != fresh.approvedVersionId ||
        intent.version != fresh.version || intent.amountCents != proposed.amountCents ||
        intent.key != proposed.key) { throw StateError('Existing deposit requires reconciliation'); }
    return _send(intent);
  }

  /// Explicit retry of exactly the saved command, never a new payment.
  /// The server performs idempotent replay or rejects if no longer eligible.
  Future<DepositReceipt> retryPending(DepositIntent reviewed) async {
    await requireWriter();
    final intent = await pending(reviewed.listingId);
    if (intent == null || intent.actorId != actorId || !sameDepositIntent(intent,reviewed)) {
      throw StateError('No matching pending deposit');
    }
    return _send(intent);
  }

  Future<DepositReceipt> _send(DepositIntent intent) async {
    await requireWriter();
    final result = await post('/api/v1/me/listings/${intent.listingId}/deposit',
      {'amountCents': intent.amountCents}, idempotencyKey: intent.key);
    if(!isCurrent)throw StateError('Session changed; reconcile saved intent');
    final receipt = DepositReceipt.fromJson(result);
    await store.confirm(intent, receipt);
    return receipt;
  }
}
