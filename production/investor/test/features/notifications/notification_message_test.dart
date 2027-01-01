import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/features/notifications/data/notification_message.dart';

void main() {
  const id = '01900000-0000-7000-8000-000000000001';
  String open(String notice, [String? record = id]) =>
      NotificationMessage(notice: notice, recordId: record).destination;

  test('each notification opens its screen', () {
    expect(open('kyc.approved'), '/kyc/status');
    expect(open('registration.reopened'), '/kyc/status');
    expect(open(NotificationMessage.idExpiry), '/kyc/status');
    expect(open('listing.approved'), '/opportunities/$id');
    expect(open(NotificationMessage.funding), '/opportunities/$id');
    expect(open('listing.funded'), '/portfolio/$id');
    expect(open('listing.staff_funded'), '/portfolio/$id');
    expect(open('shipment.delay_reported'), '/portfolio/$id');
    expect(open('expense.closed'), '/portfolio/$id');
    expect(open('wallet.topup_credited'), '/wallet/add');
    expect(open('withdrawal.paid'), '/wallet/withdraw');
    expect(open('contribution.refunded'), '/wallet');
  });

  test('an unknown notice or unusable record opens the inbox', () {
    expect(open('account_notice'), notificationInboxPath);
    expect(open('shipment.start', null), notificationInboxPath);
    expect(open('shipment.start', '../wallet'), notificationInboxPath);
  });

  test('push data survives the trip through a local payload', () {
    final message = NotificationMessage.fromData({
      'notice': 'shipment.start',
      'recordId': id,
      'notificationId': id,
    })!;
    final back = NotificationMessage.fromPayload(message.toPayload())!;
    expect(back.destination, message.destination);
    expect(back.id, id);
    expect(NotificationMessage.fromPayload('not json'), isNull);
    expect(NotificationMessage.fromData({}), isNull);
  });
}
