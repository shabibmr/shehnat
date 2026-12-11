import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_deal_broker/features/onboarding/domain/registration.dart';

const id = '11111111-1111-1111-1111-111111111111';
RegistrationApplication application(String status) => RegistrationApplication.fromJson({
  'id': id, 'application_type': 'manager_registration', 'status': status, 'version': 2,
});
void main() {
  final draft = BrokerRegistrationDraft(tradingName: 'Synthetic trader',
      countryId: id, activities: 'Synthetic trade', years: 2, shipments: 3);
  final evidence = ScannedEvidence.fromJson('trading_profile',
      {'documentVersionId': id, 'scanStatus': 'clean'});
  test('only draft and returned can submit; rejection is final', () {
    for (final status in ['draft', 'returned']) {
      expect(draft.payload(application(status), evidence, acknowledged: true)['version'], 2);
    }
    for (final status in ['rejected','approved','submitted','under_review']) {
      expect(() => draft.payload(application(status), evidence, acknowledged: true), throwsStateError);
    }
  });
  test('consent and clean evidence required', () {
    expect(() => draft.payload(application('draft'), evidence, acknowledged: false), throwsStateError);
    expect(() => ScannedEvidence.fromJson('trading_profile',
        {'documentVersionId': id, 'scanStatus': 'pending'}), throwsStateError);
  });
}
