import 'package:shehnat_investor/models/json_read.dart';

class TopUpRequest {
  TopUpRequest.fromJson(Map<String, dynamic> json)
    : id = reqString(json, 'id'),
      amountCents = reqCents(json, 'amount_cents'),
      currency = reqString(json, 'currency_code'),
      status = reqString(json, 'status'),
      createdAt = reqString(json, 'created_at'),
      expiresAt = optString(json, 'expires_at') {
    if (currency != 'USD' || BigInt.parse(amountCents) <= BigInt.zero ||
        !const {'pending','processing','credited','failed','expired','review'}.contains(status)) {
      throw const FormatException('Unexpected payment request');
    }
  }
  final String id, amountCents, currency, status, createdAt;
  final String? expiresAt;
}

class TopUpHistory {
  TopUpHistory.fromJson(Map<String, dynamic> json)
    : items = List.unmodifiable(reqItems(json, TopUpRequest.fromJson)),
      hasMore = reqBool(json, 'hasMore'),
      initiationEnabled = reqBool(json, 'initiationEnabled'),
      currency = reqString(json, 'currency'),
      unavailableReason = reqString(json, 'unavailableReason') {
    if (currency != 'USD') throw const FormatException('Unexpected currency');
  }
  final List<TopUpRequest> items;
  final bool hasMore, initiationEnabled;
  final String currency, unavailableReason;
}
