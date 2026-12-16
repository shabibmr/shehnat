import 'package:shehnat_investor/models/json_read.dart';

const noticeLabels=<String,String>{
  'account_notice':'Account notice',
  'kyc.submitted':'Identity check submitted',
  'kyc.approved':'Identity check approved',
  'kyc.rejected':'Identity check rejected',
  'kyc.returned':'Identity check returned',
  'manager.submitted':'Manager application submitted',
  'manager.approved':'Manager application approved',
  'manager.rejected':'Manager application rejected',
  'manager.returned':'Manager application returned',
  'registration.reopened':'Registration reopened',
  'listing.approved':'Listing approved',
  'listing.review_closed':'Listing review closed',
  'listing.funded':'Listing funding recorded',
  'listing.withdrawn':'Listing withdrawn',
  'overrun.approve':'Expense overrun approved',
  'overrun.reject':'Expense overrun rejected',
  'overrun.cancel':'Expense overrun cancelled',
  'overrun.execute':'Expense overrun executed',
  'proceeds.approve':'Proceeds use approved',
  'proceeds.reject':'Proceeds use rejected',
  'proceeds.cancel':'Proceeds use cancelled',
  'proceeds.consumed':'Proceeds use recorded',
  'shipment.activate':'Shipment activated',
  'shipment.start':'Shipment started',
  'shipment.complete':'Shipment completed',
  'shipment.verify':'Shipment verified',
  'shipment.amendment_applied':'Shipment schedule updated',
  'shipment.delay_reported':'Shipment delay reported',
  'shipment.delay_resolved':'Shipment delay resolved',
  'expense.proposed':'Shipment expense proposed',
  'expense.approved':'Shipment expense approved',
  'expense.rejected':'Shipment expense rejected',
  'expense.closed':'Shipment expense closed',
  'withdrawal.pending':'Withdrawal requested',
  'withdrawal.review':'Withdrawal in review',
  'withdrawal.approved':'Withdrawal approved',
  'withdrawal.rejected':'Withdrawal rejected',
  'withdrawal.paid':'Withdrawal recorded as paid',
  'withdrawal.failed':'Withdrawal failed',
  'contribution.refunded':'Contribution refund recorded',
  'wallet.topup_credited':'Wallet top-up recorded',
  'wallet.topup_reversed':'Wallet top-up reversal recorded',
};

final class InboxItem {
  InboxItem.fromJson(Map<String,dynamic> json)
    : id=reqString(json,'id'), createdAt=reqString(json,'created_at'),
      deliveredAt=reqString(json,'delivered_at'), readAt=optString(json,'read_at'),
      notice=reqString(json,'notice') {
    if(!validId(id)||!noticeLabels.containsKey(notice))throw const FormatException('Invalid notification');
  }
  const InboxItem._(this.id,this.createdAt,this.deliveredAt,this.readAt,this.notice);
  final String id,createdAt,deliveredAt,notice;
  final String? readAt;
  static bool validId(String value)=>RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$').hasMatch(value);
  String get label=>noticeLabels[notice]!;
  InboxItem read(String time)=>InboxItem._(id,createdAt,deliveredAt,time,notice);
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
