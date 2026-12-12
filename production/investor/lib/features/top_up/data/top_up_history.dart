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
  TopUpHistory.fromJson(Map<String,dynamic> json)
    : this._(reqItems(json,TopUpRequest.fromJson),reqBool(json,'hasMore'),
        reqBool(json,'initiationEnabled'),reqString(json,'currency'),
        reqString(json,'unavailableReason'),optString(json,'nextCursor'));
  TopUpHistory._(List<TopUpRequest> rows,this.hasMore,this.initiationEnabled,
    this.currency,this.unavailableReason,this.nextCursor):items=List.unmodifiable(rows){
    if(currency!='USD'||(nextCursor!=null&&(!hasMore||items.isEmpty||
      items.last.id!=nextCursor||!_uuid.hasMatch(nextCursor!)))){
      throw const FormatException('Invalid payment history');
    }
  }
  static final _uuid=RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');
  final List<TopUpRequest> items;
  final bool hasMore,initiationEnabled;
  final String currency,unavailableReason;
  final String? nextCursor;
  bool get canLoadMore=>hasMore&&nextCursor!=null;

  TopUpHistory append(TopUpHistory page){
    if(!canLoadMore||page.currency!=currency||page.nextCursor==nextCursor){
      throw const FormatException('Invalid payment history continuation');
    }
    final merged=<String,TopUpRequest>{
      for(final row in items)row.id:row,
      for(final row in page.items)row.id:row,
    };
    // The cursor belongs to the incoming page, not necessarily to the final
    // element after overlap deduplication. Validate each server page first.
    if(page.hasMore&&merged.length==items.length){
      throw const FormatException('Non-advancing payment history');
    }
    return TopUpHistory._(merged.values.toList(),page.hasMore,page.initiationEnabled,
      page.currency,page.unavailableReason,page.nextCursor);
  }
}
