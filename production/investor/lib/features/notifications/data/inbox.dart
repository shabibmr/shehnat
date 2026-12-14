import 'package:shehnat_investor/models/json_read.dart';

final class InboxItem {
  InboxItem.fromJson(Map<String,dynamic> json)
    : id=reqString(json,'id'), createdAt=reqString(json,'created_at'),
      deliveredAt=reqString(json,'delivered_at'), readAt=optString(json,'read_at') {
    if(!validId(id))throw const FormatException('Invalid notification ID');
    validateTimestamp(createdAt);
    validateTimestamp(deliveredAt);
    if(readAt!=null)validateTimestamp(readAt!);
  }
  const InboxItem._(this.id,this.createdAt,this.deliveredAt,this.readAt);
  final String id,createdAt,deliveredAt;
  final String? readAt;
  static bool validId(String value)=>RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$').hasMatch(value);
  static void validateTimestamp(String value) {
    final parsed=DateTime.tryParse(value);
    if(parsed==null||!parsed.isUtc)throw const FormatException('Invalid notification timestamp');
  }
  InboxItem read(String time){
    validateTimestamp(time);
    return InboxItem._(id,createdAt,deliveredAt,time);
  }
}

final class InboxPage {
  InboxPage.fromJson(Map<String,dynamic> json)
    : items=List.unmodifiable(reqItems(json,InboxItem.fromJson)),
      nextCursor=optString(json,'nextCursor'),unreadCount=reqString(json,'unreadCount'){
    if(!RegExp(r'^(0|[1-9][0-9]*)
        (nextCursor!=null && (!InboxItem.validId(nextCursor!) || items.isEmpty || items.last.id!=nextCursor))){
      throw const FormatException('Invalid notification page');
    }
  }
  final List<InboxItem> items;
  final String? nextCursor;
  final String unreadCount;
}
).hasMatch(unreadCount) ||
        items.map((item)=>item.id.toLowerCase()).toSet().length!=items.length ||
        items.asMap().entries.any((entry)=>entry.key>0 &&
          items[entry.key-1].id.toLowerCase().compareTo(entry.value.id.toLowerCase())<=0) ||
        (nextCursor!=null && (!InboxItem.validId(nextCursor!) || items.isEmpty || items.last.id!=nextCursor))){
      throw const FormatException('Invalid notification page');
    }
  }
  final List<InboxItem> items;
  final String? nextCursor;
  final String unreadCount;
}
