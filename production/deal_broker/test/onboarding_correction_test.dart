import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_deal_broker/core/data/api_client.dart';
import 'package:shehnat_deal_broker/core/domain/session_repository.dart';
import 'package:shehnat_deal_broker/features/onboarding/data/onboarding_repository.dart';
import 'package:shehnat_deal_broker/features/onboarding/domain/registration.dart';
void main(){
  test('approved exposure is exact USD cents, never an inferred balance', () {
    expect(approvedExposureUsd('12345'), 'USD 123.45');
    expect(approvedExposureUsd('999999999999999999'), 'USD 9999999999999999.99');
    expect(approvedExposureUsd(1), 'USD 0.01');
    for (final value in [null, '0', '-1', '12.5', '1e6', 1.25, 9007199254740992]) {
      expect(approvedExposureUsd(value), isNull);
    }
  });

  test('own KYC review binds application id, status and version', () async {
    const id = '11111111-1111-1111-1111-111111111111';
    final app = RegistrationApplication.fromJson({
      'id': id, 'application_type': 'identity_kyc', 'status': 'returned',
      'version': 3, 'decision_reason': 'Correction required',
    });
    final detail = <String, dynamic>{
      'id': id, 'status': 'returned', 'version': 3, 'revision': 1,
      'decisionReason': 'Correction required', 'approvalStatus': 'returned',
      'submittedAt': '2026-12-12T12:00:00Z',
    };
    final api = BrokerApiClient('https://example.test',
        SessionLease(() async => 'test-token'), MockClient((request) async {
      expect(request.method, 'GET');
      expect(request.url.path, '/api/v1/me/kyc/applications/$id');
      return http.Response(jsonEncode(detail), 200);
    }));
    addTearDown(api.invalidate);
    final repository = OnboardingRepository(api, (_, _) async {
      fail('Read must not dispatch a mutation');
    });
    final review = await repository.identityReview(app);
    expect(review.revision, 1);
    expect(review.approvalStatus, 'returned');
    expect(review.submittedAt, DateTime.utc(2026,12,12,12));
    for (final change in <String, dynamic>{
      'id': '22222222-2222-2222-2222-222222222222',
      'version': 4, 'status': 'approved', 'decisionReason': 'Changed',
    }.entries) {
      final previous = detail[change.key];
      detail[change.key] = change.value;
      await expectLater(repository.identityReview(app), throwsStateError);
      detail[change.key] = previous;
    }
  });

  test('minimum age at birthday boundary',(){
    expect(adultAt(DateTime(2008,12,12),DateTime(2026,12,11)),isFalse);
    expect(adultAt(DateTime(2008,12,11),DateTime(2026,12,11)),isTrue);
  });
  test('expired identity is not approved',(){
    final s=OnboardingSnapshot([],{}, {'kycStatus':'expired'},{},[],[]);
    expect(s.identityExpired,isTrue);expect(s.identityApproved,isFalse);
  });
}
