import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_deal_broker/core/data/api_client.dart';
import 'package:shehnat_deal_broker/core/domain/session_repository.dart';
import 'package:shehnat_deal_broker/features/onboarding/data/onboarding_repository.dart';
import 'package:shehnat_deal_broker/features/onboarding/domain/identity_verification.dart';
import 'package:shehnat_deal_broker/features/onboarding/domain/registration.dart';

const _id = '11111111-1111-1111-1111-111111111111';
RegistrationApplication app(String status, {String type = 'identity_kyc'}) => RegistrationApplication.fromJson(
    {'id': _id, 'application_type': type, 'status': status, 'version': 2, 'decision_reason': null});

void main() {
  group('identity verification plan', () {
    IdentityVerificationStage plan(String kyc, [RegistrationApplication? a]) =>
        planIdentityVerification(kycStatus: kyc, application: a);

    test('approved shared identity is reused regardless of old applications', () {
      expect(plan('approved'), IdentityVerificationStage.reuseApproved);
      expect(plan('approved', app('approved')), IdentityVerificationStage.reuseApproved);
    });
    test('only a party without KYC or application may start verification', () {
      expect(plan('not_submitted'), IdentityVerificationStage.start);
      expect(plan('not_submitted', app('withdrawn')), IdentityVerificationStage.start);
      expect(plan('pending'), IdentityVerificationStage.unavailable);
    });
    test('draft and returned applications are editable; review is read-only', () {
      expect(plan('not_submitted', app('draft')), IdentityVerificationStage.continueDraft);
      expect(plan('returned', app('returned')), IdentityVerificationStage.correctReturned);
      expect(plan('pending', app('submitted')), IdentityVerificationStage.underReview);
      expect(plan('pending', app('under_review')), IdentityVerificationStage.underReview);
    });
    test('rejection is final and expiry requires renewal', () {
      expect(plan('rejected', app('rejected')), IdentityVerificationStage.rejectedFinal);
      expect(plan('rejected'), IdentityVerificationStage.rejectedFinal);
      expect(plan('expired', app('approved')), IdentityVerificationStage.renewalRequired);
    });
    test('mismatched application type fails closed', () {
      expect(plan('not_submitted', app('draft', type: 'manager_registration')), IdentityVerificationStage.unavailable);
    });
    test('snapshot gates editing and broker registration', () {
      OnboardingSnapshot snap(String kyc, List<RegistrationApplication> apps) =>
          OnboardingSnapshot(apps, {}, {'kycStatus': kyc}, {}, [], []);
      expect(snap('approved', []).brokerRegistrationAllowed, isTrue);
      expect(snap('approved', []).identityEditable, isFalse);
      expect(snap('returned', [app('returned')]).identityEditable, isTrue);
      expect(snap('pending', [app('submitted')]).brokerRegistrationAllowed, isFalse);
      expect(snap('expired', []).brokerRegistrationAllowed, isFalse);
    });
  });

  group('no duplicate identity application or party', () {
    OnboardingRepository repo(String kyc, List<String> posts, {List<Map<String, Object?>> apps = const []}) {
      final api = BrokerApiClient('https://example.test', SessionLease(() async => 'synthetic'),
          MockClient((r) async => switch (r.url.path) {
                '/api/v1/me/applications' => http.Response(jsonEncode({'items': apps}), 200),
                '/api/v1/me/kyc/profile' => http.Response(jsonEncode({'kycStatus': kyc}), 200),
                _ => http.Response('{"code":"not_found"}', 404),
              }));
      addTearDown(api.invalidate);
      return OnboardingRepository(api, (path, body) async { posts.add(path); return {}; });
    }

    for (final kyc in ['approved', 'expired', 'rejected', 'pending']) {
      test('KYC $kyc never creates a new identity application', () async {
        final posts = <String>[];
        await expectLater(repo(kyc, posts).create('identity_kyc'), throwsStateError);
        expect(posts, isEmpty);
      });
    }

    test('a party without KYC creates exactly one identity draft', () async {
      final posts = <String>[];
      await repo('not_submitted', posts).create('identity_kyc');
      expect(posts, ['/api/v1/me/applications']);
    });

    test('an existing identity application is returned, not duplicated', () async {
      final posts = <String>[];
      final result = await repo('not_submitted', posts, apps: [
        {'id': _id, 'application_type': 'identity_kyc', 'status': 'draft', 'version': 1, 'decision_reason': null},
      ]).create('identity_kyc');
      expect(result.single.id, _id);
      expect(posts, isEmpty);
    });

    test('broker registration requires the approved shared identity', () async {
      final posts = <String>[];
      await expectLater(repo('pending', posts).create('manager_registration'), throwsStateError);
      expect(posts, isEmpty);
      await repo('approved', posts).create('manager_registration');
      expect(posts, ['/api/v1/me/applications']);
    });
  });
}
