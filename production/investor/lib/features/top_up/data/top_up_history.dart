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
  factory TopUpHistory.fromJson(Map<String,dynamic> json){
    final items=reqItems(json,TopUpRequest.fromJson);
    final more=reqBool(json,'hasMore');
    final offset=json['nextOffset']==null?null:reqInt(json,'nextOffset');
    final currency=reqString(json,'currency');
    if(currency!='USD'||(offset!=null&&(!more||offset<1||offset>100000||items.isEmpty))){
      throw const FormatException('Unexpected payment history page');
    }
    return TopUpHistory._(items,more,reqBool(json,'initiationEnabled'),
      currency,reqString(json,'unavailableReason'),offset);
  }
  TopUpHistory._(List<TopUpRequest> rows,this.hasMore,this.initiationEnabled,
    this.currency,this.unavailableReason,this.nextOffset):items=List.unmodifiable(rows);
  final List<TopUpRequest> items;
  final bool hasMore,initiationEnabled;
  final String currency,unavailableReason;
  // Legacy history is bounded. Never invent an offset when the server does not advertise one.
  final int? nextOffset;
  bool get canLoadMore=>hasMore&&nextOffset!=null;
  TopUpHistory append(TopUpHistory page){
    if(!canLoadMore||page.currency!=currency||
       (page.nextOffset!=null&&page.nextOffset!<=nextOffset!)){
      throw const FormatException('Non-advancing payment history page');
    }
    return TopUpHistory._(
      {...{for(final row in items)row.id:row},for(final row in page.items)row.id:row}.values.toList(),
      page.hasMore,page.initiationEnabled,page.currency,page.unavailableReason,page.nextOffset);
  }
}
