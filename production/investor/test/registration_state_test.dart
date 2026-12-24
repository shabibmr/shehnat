import 'package:shehnat_investor/l10n/investor_strings.dart';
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
    expect(verificationMessage(const InvestorStrings(), 'rejected'), contains('unavailable'));
  });
  test('only draft and returned allow submission; unknown fails closed', () {
    for (final status in ['submitted', 'under_review', 'approved', 'withdrawn', 'unknown']) {
      expect(application(status).canSubmit, isFalse);
    }
    expect(application('draft').canSubmit, isTrue);
    expect(registrationStatusLabel('unknown'), 'Status unavailable');
  });
  test('the party outcome wins once final, otherwise the newest application', () {
    RegistrationStates states(String kyc, List<String> applications) =>
      RegistrationStates(Party.fromJson({'id':'p','display_name':'A','status':'active','kyc_status':kyc,'version':1}),
        [for (final status in applications) application(status)]);
    expect(effectiveVerificationStatus(states('not_submitted', [])), 'not_submitted');
    expect(effectiveVerificationStatus(states('pending', ['returned', 'withdrawn'])), 'returned');
    expect(effectiveVerificationStatus(states('expired', ['approved'])), 'expired');
    expect(effectiveVerificationStatus(states('approved', ['draft'])), 'approved');
  });
}
