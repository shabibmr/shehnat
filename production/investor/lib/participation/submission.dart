import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shehnat_investor/models/json_read.dart';

/// Exact input conversion. No doubles, scientific notation or implicit rounding.
String centsFromUsd(String input) {
  final text = input.trim();
  if (!RegExp(r'^(0|[1-9][0-9]{0,7})(\.[0-9]{1,2})?$').hasMatch(text)) {
    throw const FormatException(
      'Enter a USD amount with up to two decimal places.',
    );
  }
  final parts = text.split('.');
  final cents =
      BigInt.parse(parts[0]) * BigInt.from(100) +
      BigInt.parse(parts.length == 1 ? '0' : parts[1].padRight(2, '0'));
  if (cents <= BigInt.zero) {
    throw const FormatException('Enter an amount greater than zero.');
  }
  return cents.toString();
}

String? validateContribution(
  String amount,
  String balance,
  String remaining,
  String minimum,
) {
  if (!RegExp(r'^[1-9][0-9]{0,9}
  if (n > BigInt.parse(balance)) {
    return 'The amount exceeds your available wallet balance.';
  }
  if (n > r) return 'The amount exceeds the remaining funding.';
  if (n < BigInt.parse(minimum) && n != r) {
    return 'Meet the minimum participation amount, or fund the exact remaining balance.';
  }
  return null;
}

/// Acknowledgment of the already-approved listing and financial-rule revisions.
/// This is not publication or acceptance of a new legal document.
final class InvestmentReview {
  const InvestmentReview(this.listingVersionId, this.ruleCode, this.ruleRevision);
  final String listingVersionId, ruleCode;
  final int ruleRevision;
  Map<String,dynamic> toJson()=>{'listingVersionId':listingVersionId,'ruleCode':ruleCode,'ruleRevision':ruleRevision,'riskAcknowledged':true};
  factory InvestmentReview.fromJson(Map<String,dynamic> j) {
    if (!reqBool(j,'riskAcknowledged')) throw const FormatException('missing acknowledgment');
    final version=reqString(j,'listingVersionId'),code=reqString(j,'ruleCode'),revision=reqInt(j,'ruleRevision');
    if(version.isEmpty||code.isEmpty||revision<1)throw const FormatException('invalid review');
    return InvestmentReview(version,code,revision);
  }
  @override
  bool operator ==(Object other)=>other is InvestmentReview&&other.listingVersionId==listingVersionId&&other.ruleCode==ruleCode&&other.ruleRevision==ruleRevision;
  @override
  int get hashCode=>Object.hash(listingVersionId,ruleCode,ruleRevision);
}

class PendingContribution {
  const PendingContribution({required this.amountCents, required this.key, this.review});
  final String amountCents, key;
  final InvestmentReview? review;
  String encode() => jsonEncode({'amountCents': amountCents, 'key': key, if(review!=null)'review':review!.toJson()});
  factory PendingContribution.decode(String raw) {
    final j = asMap(jsonDecode(raw));
    final amount=reqCents(j,'amountCents'), key=reqString(j,'key');
    if(!RegExp(r'^[1-9][0-9]{0,9}
  }
}

abstract interface class PendingStore {
  Future<PendingContribution?> read(String accountId, String listingId);
  Future<void> write(
    String accountId,
    String listingId,
    PendingContribution pending,
  );
  Future<void> clear(String accountId, String listingId);
}

class SecurePendingStore implements PendingStore {
  const SecurePendingStore();
  static const _storage = FlutterSecureStorage();
  String _key(String a, String l) => 'participation:$a:$l';
  @override
  Future<PendingContribution?> read(String a, String l) async {
    final raw = await _storage.read(key: _key(a, l));
    return raw == null ? null : PendingContribution.decode(raw);
  }

  @override
  Future<void> write(String a, String l, PendingContribution p) =>
      _storage.write(key: _key(a, l), value: p.encode());
  @override
  Future<void> clear(String a, String l) => _storage.delete(key: _key(a, l));
}

String newContributionKey() {
  final r = Random.secure();
  return 'investor-${List.generate(24, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join()}';
}

class ContributionReceipt {
  ContributionReceipt.fromJson(Map<String, dynamic> json)
    : contributionId = reqString(json, 'contributionId'),
      journalId = reqString(json, 'journalId'),
      replayed = reqBool(json, 'replayed');
  final String contributionId, journalId;
  final bool replayed;
}
).hasMatch(amount)) {
    return 'Enter a positive amount within the supported request limit.';
  }
  final n = BigInt.parse(amount), r = BigInt.parse(remaining);
  if (n > BigInt.parse(balance)) {
    return 'The amount exceeds your available wallet balance.';
  }
  if (n > r) return 'The amount exceeds the remaining funding.';
  if (n < BigInt.parse(minimum) && n != r) {
    return 'Meet the minimum participation amount, or fund the exact remaining balance.';
  }
  return null;
}

class PendingContribution {
  const PendingContribution({required this.amountCents, required this.key});
  final String amountCents, key;
  String encode() => jsonEncode({'amountCents': amountCents, 'key': key});
  factory PendingContribution.decode(String raw) {
    final j = asMap(jsonDecode(raw));
    return PendingContribution(
      amountCents: reqCents(j, 'amountCents'),
      key: reqString(j, 'key'),
    );
  }
}

abstract interface class PendingStore {
  Future<PendingContribution?> read(String accountId, String listingId);
  Future<void> write(
    String accountId,
    String listingId,
    PendingContribution pending,
  );
  Future<void> clear(String accountId, String listingId);
}

class SecurePendingStore implements PendingStore {
  const SecurePendingStore();
  static const _storage = FlutterSecureStorage();
  String _key(String a, String l) => 'participation:$a:$l';
  @override
  Future<PendingContribution?> read(String a, String l) async {
    final raw = await _storage.read(key: _key(a, l));
    return raw == null ? null : PendingContribution.decode(raw);
  }

  @override
  Future<void> write(String a, String l, PendingContribution p) =>
      _storage.write(key: _key(a, l), value: p.encode());
  @override
  Future<void> clear(String a, String l) => _storage.delete(key: _key(a, l));
}

String newContributionKey() {
  final r = Random.secure();
  return 'investor-${List.generate(24, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join()}';
}

class ContributionReceipt {
  ContributionReceipt.fromJson(Map<String, dynamic> json)
    : contributionId = reqString(json, 'contributionId'),
      journalId = reqString(json, 'journalId'),
      replayed = reqBool(json, 'replayed');
  final String contributionId, journalId;
  final bool replayed;
}
).hasMatch(amount)||!RegExp(r'^[A-Za-z0-9_.:-]{1,100}
  }
}

abstract interface class PendingStore {
  Future<PendingContribution?> read(String accountId, String listingId);
  Future<void> write(
    String accountId,
    String listingId,
    PendingContribution pending,
  );
  Future<void> clear(String accountId, String listingId);
}

class SecurePendingStore implements PendingStore {
  const SecurePendingStore();
  static const _storage = FlutterSecureStorage();
  String _key(String a, String l) => 'participation:$a:$l';
  @override
  Future<PendingContribution?> read(String a, String l) async {
    final raw = await _storage.read(key: _key(a, l));
    return raw == null ? null : PendingContribution.decode(raw);
  }

  @override
  Future<void> write(String a, String l, PendingContribution p) =>
      _storage.write(key: _key(a, l), value: p.encode());
  @override
  Future<void> clear(String a, String l) => _storage.delete(key: _key(a, l));
}

String newContributionKey() {
  final r = Random.secure();
  return 'investor-${List.generate(24, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join()}';
}

class ContributionReceipt {
  ContributionReceipt.fromJson(Map<String, dynamic> json)
    : contributionId = reqString(json, 'contributionId'),
      journalId = reqString(json, 'journalId'),
      replayed = reqBool(json, 'replayed');
  final String contributionId, journalId;
  final bool replayed;
}
).hasMatch(amount)) {
    return 'Enter a positive amount within the supported request limit.';
  }
  final n = BigInt.parse(amount), r = BigInt.parse(remaining);
  if (n > BigInt.parse(balance)) {
    return 'The amount exceeds your available wallet balance.';
  }
  if (n > r) return 'The amount exceeds the remaining funding.';
  if (n < BigInt.parse(minimum) && n != r) {
    return 'Meet the minimum participation amount, or fund the exact remaining balance.';
  }
  return null;
}

class PendingContribution {
  const PendingContribution({required this.amountCents, required this.key});
  final String amountCents, key;
  String encode() => jsonEncode({'amountCents': amountCents, 'key': key});
  factory PendingContribution.decode(String raw) {
    final j = asMap(jsonDecode(raw));
    return PendingContribution(
      amountCents: reqCents(j, 'amountCents'),
      key: reqString(j, 'key'),
    );
  }
}

abstract interface class PendingStore {
  Future<PendingContribution?> read(String accountId, String listingId);
  Future<void> write(
    String accountId,
    String listingId,
    PendingContribution pending,
  );
  Future<void> clear(String accountId, String listingId);
}

class SecurePendingStore implements PendingStore {
  const SecurePendingStore();
  static const _storage = FlutterSecureStorage();
  String _key(String a, String l) => 'participation:$a:$l';
  @override
  Future<PendingContribution?> read(String a, String l) async {
    final raw = await _storage.read(key: _key(a, l));
    return raw == null ? null : PendingContribution.decode(raw);
  }

  @override
  Future<void> write(String a, String l, PendingContribution p) =>
      _storage.write(key: _key(a, l), value: p.encode());
  @override
  Future<void> clear(String a, String l) => _storage.delete(key: _key(a, l));
}

String newContributionKey() {
  final r = Random.secure();
  return 'investor-${List.generate(24, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join()}';
}

class ContributionReceipt {
  ContributionReceipt.fromJson(Map<String, dynamic> json)
    : contributionId = reqString(json, 'contributionId'),
      journalId = reqString(json, 'journalId'),
      replayed = reqBool(json, 'replayed');
  final String contributionId, journalId;
  final bool replayed;
}
).hasMatch(key))throw const FormatException('invalid saved contribution');
    return PendingContribution(amountCents:amount,key:key,review:j['review']==null?null:InvestmentReview.fromJson(asMap(j['review'])));
  }
}

abstract interface class PendingStore {
  Future<PendingContribution?> read(String accountId, String listingId);
  Future<void> write(
    String accountId,
    String listingId,
    PendingContribution pending,
  );
  Future<void> clear(String accountId, String listingId);
}

class SecurePendingStore implements PendingStore {
  const SecurePendingStore();
  static const _storage = FlutterSecureStorage();
  String _key(String a, String l) => 'participation:$a:$l';
  @override
  Future<PendingContribution?> read(String a, String l) async {
    final raw = await _storage.read(key: _key(a, l));
    return raw == null ? null : PendingContribution.decode(raw);
  }

  @override
  Future<void> write(String a, String l, PendingContribution p) =>
      _storage.write(key: _key(a, l), value: p.encode());
  @override
  Future<void> clear(String a, String l) => _storage.delete(key: _key(a, l));
}

String newContributionKey() {
  final r = Random.secure();
  return 'investor-${List.generate(24, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join()}';
}

class ContributionReceipt {
  ContributionReceipt.fromJson(Map<String, dynamic> json)
    : contributionId = reqString(json, 'contributionId'),
      journalId = reqString(json, 'journalId'),
      replayed = reqBool(json, 'replayed');
  final String contributionId, journalId;
  final bool replayed;
}
).hasMatch(amount)) {
    return 'Enter a positive amount within the supported request limit.';
  }
  final n = BigInt.parse(amount), r = BigInt.parse(remaining);
  if (n > BigInt.parse(balance)) {
    return 'The amount exceeds your available wallet balance.';
  }
  if (n > r) return 'The amount exceeds the remaining funding.';
  if (n < BigInt.parse(minimum) && n != r) {
    return 'Meet the minimum participation amount, or fund the exact remaining balance.';
  }
  return null;
}

class PendingContribution {
  const PendingContribution({required this.amountCents, required this.key});
  final String amountCents, key;
  String encode() => jsonEncode({'amountCents': amountCents, 'key': key});
  factory PendingContribution.decode(String raw) {
    final j = asMap(jsonDecode(raw));
    return PendingContribution(
      amountCents: reqCents(j, 'amountCents'),
      key: reqString(j, 'key'),
    );
  }
}

abstract interface class PendingStore {
  Future<PendingContribution?> read(String accountId, String listingId);
  Future<void> write(
    String accountId,
    String listingId,
    PendingContribution pending,
  );
  Future<void> clear(String accountId, String listingId);
}

class SecurePendingStore implements PendingStore {
  const SecurePendingStore();
  static const _storage = FlutterSecureStorage();
  String _key(String a, String l) => 'participation:$a:$l';
  @override
  Future<PendingContribution?> read(String a, String l) async {
    final raw = await _storage.read(key: _key(a, l));
    return raw == null ? null : PendingContribution.decode(raw);
  }

  @override
  Future<void> write(String a, String l, PendingContribution p) =>
      _storage.write(key: _key(a, l), value: p.encode());
  @override
  Future<void> clear(String a, String l) => _storage.delete(key: _key(a, l));
}

String newContributionKey() {
  final r = Random.secure();
  return 'investor-${List.generate(24, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join()}';
}

class ContributionReceipt {
  ContributionReceipt.fromJson(Map<String, dynamic> json)
    : contributionId = reqString(json, 'contributionId'),
      journalId = reqString(json, 'journalId'),
      replayed = reqBool(json, 'replayed');
  final String contributionId, journalId;
  final bool replayed;
}
