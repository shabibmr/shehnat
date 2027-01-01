import 'dart:convert';

/// The settings switches. The server groups notices the same way.
enum NoticeGroup { identity, investments, shipments, money }

const notificationInboxPath = '/profile/notifications';

/// What a push, a local notification or a reminder says about itself.
/// Text is never carried here: it is always the app's fixed wording.
class NotificationMessage {
  const NotificationMessage({required this.notice, this.recordId, this.id});

  static const idExpiry = 'reminder.id_expiry';
  static const funding = 'reminder.funding';

  final String notice;

  /// The listing the notice is about, when the server names one.
  final String? recordId;

  /// The inbox notification, used to show each one only once.
  final String? id;

  static NotificationMessage? fromData(Map<String, dynamic> data) {
    final notice = data['notice'];
    if (notice is! String || notice.isEmpty) return null;
    String? text(String key) {
      final value = data[key];
      return value is String && value.isNotEmpty ? value : null;
    }

    return NotificationMessage(
      notice: notice,
      recordId: text('recordId'),
      id: text('notificationId'),
    );
  }

  static NotificationMessage? fromPayload(String? payload) {
    if (payload == null) return null;
    try {
      final data = jsonDecode(payload);
      return data is Map<String, dynamic> ? fromData(data) : null;
    } on FormatException {
      return null;
    }
  }

  String toPayload() => jsonEncode({
    'notice': notice,
    'recordId': ?recordId,
    'notificationId': ?id,
  });

  NoticeGroup get group => switch (notice.split('.').first) {
    'withdrawal' || 'wallet' || 'contribution' => NoticeGroup.money,
    'shipment' => NoticeGroup.shipments,
    'listing' ||
    'expense' ||
    'overrun' ||
    'proceeds' => NoticeGroup.investments,
    _ when notice == funding => NoticeGroup.investments,
    _ => NoticeGroup.identity,
  };

  /// The screen this notification opens. web/firebase-messaging-sw.js keeps
  /// the same table for clicks while the web app is closed.
  String get destination {
    final uuid = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
    );
    final record = recordId != null && uuid.hasMatch(recordId!)
        ? recordId
        : null;
    String forRecord(String base) =>
        record == null ? notificationInboxPath : '$base/$record';
    return switch (notice) {
      'listing.approved' ||
      'listing.review_closed' ||
      funding => forRecord('/opportunities'),
      'listing.funded' ||
      'listing.staff_funded' ||
      'listing.withdrawn' => forRecord('/portfolio'),
      'contribution.refunded' => '/wallet',
      idExpiry => '/kyc/status',
      _ => switch (notice.split('.').first) {
        'kyc' || 'manager' || 'registration' => '/kyc/status',
        'shipment' ||
        'expense' ||
        'overrun' ||
        'proceeds' => forRecord('/portfolio'),
        'wallet' => '/wallet/add',
        'withdrawal' => '/wallet/withdraw',
        _ => notificationInboxPath,
      },
    };
  }
}
