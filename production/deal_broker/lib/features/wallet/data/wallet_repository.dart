import 'dart:convert';
import 'dart:math';
import '../../../core/data/api_client.dart';
import '../../funding/data/secure_deposit_store.dart';
import '../../funding/domain/funding.dart';

typedef WalletPost = Future<Map<String, dynamic>> Function(
    String path, Map<String, dynamic> body, {String? idempotencyKey});

const _statuses = {'pending', 'review', 'approved', 'rejected', 'processing', 'paid', 'failed', 'cancelled'};

List<Map<String, dynamic>> _items(Object? value) =>
    [for (final item in value as List) Map<String, dynamic>.from(item as Map)];

class WalletBalance {
  WalletBalance.fromJson(Map<String, dynamic> j)
    : available = fundingCents(j['walletBalanceCents'], signed: true),
      held = fundingCents(j['withdrawalHoldCents']),
      restricted = j['withdrawalRestricted'] as bool {
    if (j['currency'] != 'USD') throw const FormatException('Unexpected currency');
  }
  final BigInt available, held;
  final bool restricted;
}

/// A destination the server has verified. Only its last four digits are sent.
class PayoutBank {
  PayoutBank.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      name = j['bank_name'] as String,
      lastFour = j['account_last_four'] as String?,
      version = j['version'] as int;
  final String id, name;
  final String? lastFour;
  final int version;
  String get label => '$name${lastFour == null ? '' : ' · •••• $lastFour'}';
}

class Withdrawal {
  Withdrawal.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      amount = fundingCents(j['amount_cents']),
      status = j['status'] as String,
      createdAt = j['created_at'] as String;
  final String id, status, createdAt;
  final BigInt amount;
}

/// One posted change to the Wallet balance.
class WalletEntry {
  WalletEntry.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      kind = j['kind'] as String,
      amount = fundingCents(j['amount_cents'], signed: true),
      postedAt = j['posted_at'] as String;
  final String id, kind, postedAt;
  final BigInt amount;
}

class TopUp {
  TopUp.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      amount = fundingCents(j['amount_cents']),
      status = j['status'] as String,
      createdAt = j['created_at'] as String;
  final String id, status, createdAt;
  final BigInt amount;
}

class WalletPageOf<T> {
  const WalletPageOf(this.items, this.next);
  final List<T> items;
  final String? next;
  WalletPageOf<T> append(WalletPageOf<T> page) => WalletPageOf([...items, ...page.items], page.next);
}

class WalletSnapshot {
  const WalletSnapshot({
    required this.balance,
    required this.requestsEnabled,
    required this.maxAmount,
    required this.banks,
    required this.withdrawals,
    required this.entries,
    required this.topUps,
  });
  /// Null until money first reaches the Wallet.
  final WalletBalance? balance;
  final bool requestsEnabled;
  final BigInt maxAmount;
  final WalletPageOf<PayoutBank> banks;
  final WalletPageOf<Withdrawal> withdrawals;
  final WalletPageOf<WalletEntry> entries;
  final WalletPageOf<TopUp> topUps;

  bool get canRequest {
    final wallet = balance;
    return requestsEnabled && wallet != null && !wallet.restricted && wallet.available > BigInt.zero;
  }

  /// Cents for a typed dollar amount, or null when it cannot be requested.
  BigInt? amountFrom(String input) {
    final match = RegExp(r'^(\d{1,9})(?:\.(\d{1,2}))?$').firstMatch(input.trim());
    if (match == null) return null;
    final cents = BigInt.parse(match[1]!) * BigInt.from(100) + BigInt.parse((match[2] ?? '').padRight(2, '0'));
    final wallet = balance;
    if (cents <= BigInt.zero || cents > maxAmount || wallet == null || cents > wallet.available) return null;
    return cents;
  }

  WalletSnapshot copyWith({
    WalletPageOf<PayoutBank>? banks,
    WalletPageOf<Withdrawal>? withdrawals,
    WalletPageOf<WalletEntry>? entries,
    WalletPageOf<TopUp>? topUps,
  }) => WalletSnapshot(
    balance: balance,
    requestsEnabled: requestsEnabled,
    maxAmount: maxAmount,
    banks: banks ?? this.banks,
    withdrawals: withdrawals ?? this.withdrawals,
    entries: entries ?? this.entries,
    topUps: topUps ?? this.topUps,
  );
}

/// A Withdrawal request as sent. It is saved before sending so that an
/// unanswered request is retried with the same key, never sent twice.
class PendingWithdrawal {
  const PendingWithdrawal(this.bankId, this.bankVersion, this.amountCents, this.key);
  factory PendingWithdrawal.decode(String raw) {
    final j = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    return PendingWithdrawal(
      fundingId(j['bankId']), j['bankVersion'] as int, fundingCents(j['amountCents']).toString(), j['key'] as String);
  }
  final String bankId, amountCents, key;
  final int bankVersion;
  String encode() => jsonEncode({'bankId': bankId, 'bankVersion': bankVersion, 'amountCents': amountCents, 'key': key});
}

String _secureKey() {
  final rng = Random.secure();
  return 'dbr-withdraw-${List.generate(32, (_) => rng.nextInt(256).toRadixString(16).padLeft(2, '0')).join()}';
}

final class WalletRepository {
  const WalletRepository(this.api, this.post, {required this.storage, this.newKey = _secureKey});
  final BrokerApiClient api;
  final WalletPost post;
  final DepositRecordStorage storage;
  final String Function() newKey;

  bool get isCurrent => api.session.isCurrent;

  /// Refusals that prove the server recorded nothing.
  static const _refused = {
    'withdrawal_rejected', 'withdrawal_forbidden', 'financial_execution_disabled', 'invalid_request',
  };

  Future<String> _storeKey() async => 'shehnat.dbr.withdrawal.v1.${fundingId((await api.get('/api/v1/me'))['id'])}';

  Future<PendingWithdrawal?> pending() async {
    final raw = await storage.read(await _storeKey());
    return raw == null || raw.isEmpty ? null : PendingWithdrawal.decode(raw);
  }

  Future<WalletPageOf<PayoutBank>> banks([String? after]) async =>
      _banks(await api.get('/api/v1/me/withdrawals/options/page${after == null ? '' : '?after=${Uri.encodeQueryComponent(after)}'}'));

  WalletPageOf<PayoutBank> _banks(Map<String, dynamic> j) => WalletPageOf(
    [for (final item in _items(j['banks'])) PayoutBank.fromJson(item)], j['nextBankCursor'] as String?);

  /// The server pages Withdrawals by offset; the cursor here is that offset.
  Future<WalletPageOf<Withdrawal>> withdrawals([int offset = 0]) async {
    final result = await api.get('/api/v1/me/withdrawals?offset=$offset');
    final items = [for (final item in _items(result['items'])) Withdrawal.fromJson(item)];
    return WalletPageOf(items, result['hasMore'] == true && items.isNotEmpty ? '${offset + items.length}' : null);
  }

  Future<WalletPageOf<WalletEntry>> entries([String? before]) async {
    final result = await api.get('/api/v1/me/wallet/transactions${before == null ? '' : '?before=${Uri.encodeQueryComponent(before)}'}');
    return WalletPageOf(
      [for (final item in _items(result['items'])) WalletEntry.fromJson(item)], result['nextCursor'] as String?);
  }

  Future<WalletPageOf<TopUp>> topUps([String? before]) async {
    final result = await api.get('/api/v1/me/wallet/top-ups${before == null ? '' : '?before=${Uri.encodeQueryComponent(before)}'}');
    return WalletPageOf(
      [for (final item in _items(result['items'])) TopUp.fromJson(item)], result['nextCursor'] as String?);
  }

  Future<WalletSnapshot> load() async {
    WalletBalance? balance;
    try {
      balance = WalletBalance.fromJson(await api.get('/api/v1/me/wallet'));
    } on ApiFailure catch (error) {
      if (error.code != 'wallet_not_provisioned') rethrow;
    }
    final options = await api.get('/api/v1/me/withdrawals/options/page');
    return WalletSnapshot(
      balance: balance,
      requestsEnabled: options['requestEnabled'] as bool,
      maxAmount: fundingCents(options['maxAmountCents']),
      banks: _banks(options),
      withdrawals: await withdrawals(),
      entries: await entries(),
      topUps: await topUps(),
    );
  }

  Future<PendingWithdrawal> prepare(PayoutBank bank, BigInt amount) async {
    if (await pending() != null) throw StateError('A saved request must be resolved first');
    final intent = PendingWithdrawal(bank.id, bank.version, amount.toString(), newKey());
    await storage.write(await _storeKey(), intent.encode());
    return intent;
  }

  /// Sends a saved request. [first] allows a definite refusal to discard it;
  /// after an unknown result only an accepted reply does.
  Future<String> send(PendingWithdrawal intent, {required bool first}) async {
    final key = await _storeKey();
    try {
      final receipt = await post('/api/v1/me/withdrawals/reviewed',
          {'bankAccountId': intent.bankId, 'bankVersion': intent.bankVersion, 'amountCents': intent.amountCents},
          idempotencyKey: intent.key);
      final status = receipt['status'] as String;
      if (!_statuses.contains(status)) throw const FormatException('Invalid withdrawal receipt');
      await storage.write(key, '');
      return status;
    } on ApiFailure catch (error) {
      if (first && _refused.contains(error.code)) await storage.write(key, '');
      rethrow;
    }
  }
}
