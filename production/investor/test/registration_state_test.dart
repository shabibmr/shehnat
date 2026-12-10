import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/registration/registration_state.dart';

void main() {
  KycApplication application(String status) => KycApplication.fromJson({
    'id': 'synthetic-id',
    'application_type': 'identity_kyc',
    'status': status,
    'current_revision': 2,
    'version': 5,
    'decision_reason': 'Correct evidence',
  });
  test('returned permits correction; rejected requires owner reopening', () {
    final returned = application('returned');
    expect(returned.canSubmit, isTrue);
    expect(returned.decisionReason, 'Correct evidence');
    expect(registrationStatusLabel(returned.status), 'Returned for correction');
    expect(application('rejected').canSubmit, isFalse);
    expect(application('rejected').requiresOwnerReopen, isTrue);
    expect(registrationActionMessage(application('rejected')), contains('unavailable'));
  });
  test('only draft and returned allow submission; unknown fails closed', () {
    for (final status in ['submitted', 'under_review', 'approved', 'withdrawn', 'unknown']) {
      expect(application(status).canSubmit, isFalse);
    }
    expect(application('draft').canSubmit, isTrue);
    expect(registrationStatusLabel('unknown'), 'Status unavailable');
  });
}
