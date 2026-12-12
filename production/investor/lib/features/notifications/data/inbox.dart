import 'package:shehnat_investor/models/json_read.dart';

final class InboxItem {
  InboxItem.fromJson(Map<String,dynamic> json)
    : id=reqString(json,'id'), createdAt=reqString(json,'created_at'),
      deliveredAt=reqString(json,'delivered_at'), readAt=optString(json,'read_at') {
    if(!validId(id))throw const FormatException('Invalid notification ID');
  }
  const InboxItem._(this.id,this.createdAt,this.deliveredAt,this.readAt);
  final String id,createdAt,deliveredAt;
  final String? readAt;
  static bool validId(String value)=>RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$').hasMatch(value);
  InboxItem read(String time)=>InboxItem._(id,createdAt,deliveredAt,time);
}

final class InboxPage {
  InboxPage.fromJson(Map<String,dynamic> json)
    : items=List.unmodifiable(reqItems(json,InboxItem.fromJson)),
      nextCursor=optString(json,'nextCursor'),unreadCount=reqString(json,'unreadCount'){
    if(!RegExp(r'^[0-9]+$').hasMatch(unreadCount) ||
        (nextCursor!=null && (!InboxItem.validId(nextCursor!) || items.isEmpty || items.last.id!=nextCursor))){
      throw const FormatException('Invalid notification page');
    }
  }
  final List<InboxItem> items;
  final String? nextCursor;
  final String unreadCount;
}
