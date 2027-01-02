import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/features/notifications/data/notification_message.dart';
import 'package:shehnat_investor/models/json_read.dart';

final noticeLabels=<String,String>{
  'account_notice':InvestorStrings().accountNotice,
  'kyc.submitted':InvestorStrings().identityCheckSubmitted,
  'kyc.approved':InvestorStrings().identityCheckApproved,
  'kyc.rejected':InvestorStrings().identityCheckRejected,
  'kyc.returned':InvestorStrings().identityCheckReturned,
  'kyc.renewal_due':InvestorStrings().idRenewalDue,
  'manager.submitted':InvestorStrings().managerApplicationSubmitted,
  'manager.approved':InvestorStrings().managerApplicationApproved,
  'manager.rejected':InvestorStrings().managerApplicationRejected,
  'manager.returned':InvestorStrings().managerApplicationReturned,
  'registration.reopened':InvestorStrings().registrationReopened,
  'listing.approved':InvestorStrings().listingApproved,
  'listing.review_closed':InvestorStrings().listingReviewClosed,
  'listing.funded':InvestorStrings().listingFundingRecorded,
  'listing.staff_funded':InvestorStrings().staffAddedInvestment,
  'listing.withdrawn':InvestorStrings().listingWithdrawn,
  'overrun.approve':InvestorStrings().expenseOverrunApproved,
  'overrun.reject':InvestorStrings().expenseOverrunRejected,
  'overrun.cancel':InvestorStrings().expenseOverrunCancelled,
  'overrun.execute':InvestorStrings().expenseOverrunExecuted,
  'proceeds.approve':InvestorStrings().proceedsUseApproved,
  'proceeds.reject':InvestorStrings().proceedsUseRejected,
  'proceeds.cancel':InvestorStrings().proceedsUseCancelled,
  'proceeds.consumed':InvestorStrings().proceedsUseRecorded,
  'shipment.activate':InvestorStrings().shipmentActivated,
  'shipment.start':InvestorStrings().shipmentStarted,
  'shipment.complete':InvestorStrings().shipmentCompleted,
  'shipment.verify':InvestorStrings().shipmentVerified,
  'shipment.amendment_applied':InvestorStrings().shipmentScheduleUpdated,
  'shipment.delay_reported':InvestorStrings().shipmentDelayReported,
  'shipment.delay_resolved':InvestorStrings().shipmentDelayResolved,
  'expense.proposed':InvestorStrings().shipmentExpenseProposed,
  'expense.approved':InvestorStrings().shipmentExpenseApproved,
  'expense.rejected':InvestorStrings().shipmentExpenseRejected,
  'expense.closed':InvestorStrings().shipmentExpenseClosed,
  'withdrawal.pending':InvestorStrings().withdrawalRequested,
  'withdrawal.review':InvestorStrings().withdrawalInReview,
  'withdrawal.approved':InvestorStrings().withdrawalApproved,
  'withdrawal.rejected':InvestorStrings().withdrawalRejected,
  'withdrawal.paid':InvestorStrings().withdrawalRecordedAsPaid,
  'withdrawal.failed':InvestorStrings().withdrawalFailed,
  'contribution.refunded':InvestorStrings().contributionRefundRecorded,
  'wallet.topup_credited':InvestorStrings().walletTopUpRecorded,
  'wallet.topup_reversed':const InvestorStrings().walletTopUpReversalRecorded,
};

final class InboxItem {
  InboxItem.fromJson(Map<String,dynamic> json)
    : id=reqString(json,'id'), createdAt=reqString(json,'created_at'),
      deliveredAt=reqString(json,'delivered_at'), readAt=optString(json,'read_at'),
      notice=reqString(json,'notice'), subject=optString(json,'subject'),
      recordId=optString(json,'record_id') {
    if(!validId(id)||!noticeLabels.containsKey(notice))throw const FormatException('Invalid notification');
    validateTimestamp(createdAt);
    validateTimestamp(deliveredAt);
    if(readAt!=null)validateTimestamp(readAt!);
  }
  const InboxItem._(this.id,this.createdAt,this.deliveredAt,this.readAt,this.notice,this.subject,this.recordId);
  final String id,createdAt,deliveredAt,notice;
  final String? readAt;
  /// The shipment the notice is about. Only the demo sends it so far.
  final String? subject;

  /// The listing the notice is about, when the server names one.
  final String? recordId;
  static bool validId(String value)=>RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$').hasMatch(value);
  String get label=>noticeLabels[notice]!;
  /// The page this notice opens; null where the inbox itself is all there is.
  String? get target {
    final path=NotificationMessage(notice:notice,recordId:recordId).destination;
    if(path!=notificationInboxPath)return path;
    // Without a record id, a list page is still better than nowhere.
    return notice=='listing.funded'||notice=='listing.staff_funded'||notice.startsWith('shipment.')?'/portfolio':null;
  }
  static void validateTimestamp(String value) {
    final parsed=DateTime.tryParse(value);
    if(parsed==null||!parsed.isUtc)throw const FormatException('Invalid notification timestamp');
  }
  InboxItem read(String time){
    validateTimestamp(time);
    return InboxItem._(id,createdAt,deliveredAt,time,notice,subject,recordId);
  }
}

final class InboxPage {
  InboxPage.fromJson(Map<String,dynamic> json)
    : items=List.unmodifiable(reqItems(json,InboxItem.fromJson)),
      nextCursor=optString(json,'nextCursor'),unreadCount=reqString(json,'unreadCount'){
    if(!RegExp(r'^(0|[1-9][0-9]*)$').hasMatch(unreadCount) ||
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
