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
}

final class FundingRepository {
  const FundingRepository(this.api, this.post,
      {required this.actorId, required this.store, required this.newKey});
  final BrokerApiClient api;
  final FundingPost post;
  final String actorId;
  final DepositIntentStore store;
  final String Function() newKey;

  Future<FundingSnapshot> load(String id) async {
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
    return FundingSnapshot(progress, wallet, lifecycle, detail, loadedAt: DateTime.now());
  }

  Future<DepositIntent?> pending(String listingId) => store.pending(fundingId(actorId), fundingId(listingId));

  Future<DepositReceipt> pay(FundingSnapshot reviewed) async {
    final id = reviewed.progress.id;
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
        intent.key != proposed.key) throw StateError('Existing deposit requires reconciliation');
    return _send(intent);
  }

  /// Explicit retry of exactly the saved command, never a new payment.
  /// The server performs idempotent replay or rejects if no longer eligible.
  Future<DepositReceipt> retryPending(String listingId) async {
    final intent = await pending(listingId);
    if (intent == null || intent.actorId != actorId || intent.listingId != listingId) {
      throw StateError('No matching pending deposit');
    }
    return _send(intent);
  }

  Future<DepositReceipt> _send(DepositIntent intent) async {
    final result = await post('/api/v1/me/listings/${intent.listingId}/deposit',
      {'amountCents': intent.amountCents}, idempotencyKey: intent.key);
    final receipt = DepositReceipt.fromJson(result);
    await store.confirm(intent, receipt);
    return receipt;
  }
}
