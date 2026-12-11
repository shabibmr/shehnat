import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_deal_broker/features/onboarding/domain/registration.dart';
void main(){
  test('minimum age at birthday boundary',(){
    expect(adultAt(DateTime(2008,12,12),DateTime(2026,12,11)),isFalse);
    expect(adultAt(DateTime(2008,12,11),DateTime(2026,12,11)),isTrue);
  });
  test('expired identity is not approved',(){
    final s=OnboardingSnapshot([],{}, {'kycStatus':'expired'},{},[],[]);
    expect(s.identityExpired,isTrue);expect(s.identityApproved,isFalse);
  });
}
