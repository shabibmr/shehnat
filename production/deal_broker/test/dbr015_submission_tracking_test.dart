import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_deal_broker/features/onboarding/domain/broker_registration.dart';
import 'package:shehnat_deal_broker/features/onboarding/domain/registration.dart';
import 'package:shehnat_deal_broker/features/onboarding/presentation/bloc/onboarding_bloc.dart';
import 'package:shehnat_deal_broker/features/onboarding/presentation/bloc/onboarding_event.dart';
import 'package:shehnat_deal_broker/features/onboarding/presentation/registration_tracking_panel.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'support/onboarding_server.dart';

final pdfBytes = Uint8List.fromList(utf8.encode('%PDF-1.4 synthetic'));

RegistrationApplication app(String status, {int version = 2, String? reason, int? revision}) =>
    RegistrationApplication.fromJson({'id': appId, 'application_type': 'manager_registration',
      'status': status, 'version': version, 'decision_reason': reason, 'current_revision': revision});
final draft = BrokerRegistrationDraft(tradingName: 'Synthetic Trading', countryId: countryId,
    activities: 'Spices import', years: 4, shipments: 12);
final evidence = ScannedEvidence.fromJson('trading_profile', {'documentVersionId': versionId, 'scanStatus': 'clean'});

void main() {
  group('registration tracking', () {
    test('maps own application and role to the broker-facing stage', () {
      RegistrationStage s(String? status, [Object? role]) =>
          RegistrationTracking.of(status == null ? null : app(status), role).stage;
      expect(s(null), RegistrationStage.notStarted);
      expect(s('draft'), RegistrationStage.draft);
      expect(s('submitted'), RegistrationStage.pendingReview);
      expect(s('under_review'), RegistrationStage.underReview);
      expect(s('returned'), RegistrationStage.returned);
      expect(s('rejected'), RegistrationStage.rejected);
      expect(s('approved'), RegistrationStage.approvedAwaitingActivation);
      expect(s('approved', 'active'), RegistrationStage.active);
      expect(() => s('mystery'), throwsStateError);
    });
    test('only draft and returned may submit; rejection is final', () {
      expect(RegistrationTracking.of(app('draft'), null).canSubmit, isTrue);
      expect(RegistrationTracking.of(app('returned', reason: 'Add evidence'), null).canSubmit, isTrue);
      for (final st in ['submitted', 'under_review', 'rejected', 'approved']) {
        expect(RegistrationTracking.of(app(st), null).canSubmit, isFalse);
      }
      expect(RegistrationTracking.of(app('returned', reason: 'Add evidence', revision: 1), null).reason, 'Add evidence');
    });
    test('submission receipt must match application, next version and status', () {
      final a = app('draft');
      final ok = {'applicationId': appId, 'revision': 1, 'approvalRequestId': approvalId, 'status': 'submitted', 'version': 3};
      expect(ManagerSubmissionReceipt.fromJson(ok, a).revision, 1);
      for (final bad in [{...ok, 'version': 4}, {...ok, 'status': 'draft'}, {...ok, 'applicationId': docId}, {...ok, 'revision': 0}]) {
        expect(() => ManagerSubmissionReceipt.fromJson(bad, a), throwsStateError);
      }
    });
  });

  group('agreement and declarations', () {
    final json = {'id': docId, 'code': agreementCode, 'locale': 'en', 'revision': 2, 'title': 'T',
      'body': 'Body', 'contentHash': 'b' * 64};
    test('agreement must match the configured code and carry a content hash', () {
      expect(BrokerAgreement.fromJson(json, agreementCode).revision, 2);
      expect(() => BrokerAgreement.fromJson(json, 'other'), throwsFormatException);
      expect(() => BrokerAgreement.fromJson({...json, 'contentHash': 'xyz'}, agreementCode), throwsFormatException);
    });
    test('consent confirms only the exact revision and text', () {
      final agreement = BrokerAgreement.fromJson(json, agreementCode);
      final consent = {'legalDocumentId': docId, 'revision': 2, 'contentHash': 'b' * 64, 'accepted': true};
      expect(AgreementConsent.fromJson(consent).confirms(agreement), isTrue);
      expect(AgreementConsent.fromJson({...consent, 'revision': 1}).confirms(agreement), isFalse);
      expect(AgreementConsent.fromJson({...consent, 'contentHash': 'c' * 64}).confirms(agreement), isFalse);
      expect(AgreementConsent.fromJson({...consent, 'accepted': false}).confirms(agreement), isFalse);
    });
    test('acceptance is idempotent per revision and confirmed by re-read', () async {
      final server = OnboardingServer();
      final repo = server.repository();
      final agreement = (await repo.brokerAgreement())!;
      final consent = await repo.acceptAgreement(agreement);
      expect(consent.confirms(agreement), isTrue);
      final post = server.requests.singleWhere((r) => r.method == 'POST');
      expect(post.headers['idempotency-key'], 'dbr-agreement:$docId');
    });
    test('mismatched consent receipt is rejected', () async {
      final server = OnboardingServer()..receiptHash = 'c' * 64;
      final repo = server.repository();
      await expectLater(repo.acceptAgreement((await repo.brokerAgreement())!), throwsStateError);
    });
    test('unconfigured or unpublished agreement keeps submission closed', () async {
      expect(await OnboardingServer().repository(code: '').brokerAgreement(), isNull);
      expect(await (OnboardingServer()..agreementPublished = false).repository().brokerAgreement(), isNull);
      expect(await OnboardingServer().repository(code: 'bad.code').brokerAgreement(), isNull);
    });
  });

  group('versioned duplicate-safe submission', () {
    test('accepted agreement submits the exact payload once and clears progress', () async {
      final store = MemoryProgressStore();
      final server = OnboardingServer()..consentAccepted = true;
      final repo = server.repository(progress: store);
      final current = (await repo.applications()).single;
      store.saved[appId] = RegistrationProgress(TraderType.individual, {'tradingName': 'x'}, null);
      final apps = await repo.submitBroker(current, draft, evidence, acknowledged: true);
      expect(apps.single.status, 'submitted');
      expect(server.count('POST', '/manager-applications/'), 1);
      expect(store.saved, isEmpty);
    });
    test('no accepted agreement means no submission request', () async {
      final server = OnboardingServer();
      final repo = server.repository();
      final current = (await repo.applications()).single;
      await expectLater(repo.submitBroker(current, draft, evidence, acknowledged: true), throwsStateError);
      expect(server.count('POST', '/manager-applications/'), 0);
    });
    test('missing declaration fails before dispatch', () async {
      final server = OnboardingServer()..consentAccepted = true;
      final repo = server.repository();
      final current = (await repo.applications()).single;
      await expectLater(repo.submitBroker(current, draft, evidence, acknowledged: false), throwsStateError);
      expect(server.count('POST', '/manager-applications/'), 0);
    });
    test('stale version is refused without dispatch; mismatched receipt is not trusted', () async {
      final server = OnboardingServer()..consentAccepted = true;
      final repo = server.repository();
      final stale = app('draft', version: 1);
      await expectLater(repo.submitBroker(stale, draft, evidence, acknowledged: true), throwsStateError);
      expect(server.count('POST', '/manager-applications/'), 0);
      server.submitResponse = {'applicationId': appId, 'revision': 1, 'approvalRequestId': approvalId, 'status': 'submitted', 'version': 9};
      final current = (await repo.applications()).single;
      await expectLater(repo.submitBroker(current, draft, evidence, acknowledged: true), throwsStateError);
      expect(server.count('POST', '/manager-applications/'), 1);
    });
    test('BLoC never replays an unconfirmed submission and re-reads the status', () async {
      final server = OnboardingServer()..consentAccepted = true..submitStatus = 503;
      final bloc = OnboardingBloc(server.repository(), isCurrent: () => true);
      addTearDown(bloc.close);
      bloc.add(const OnboardingLoad());
      await pumpEventQueue();
      bloc.add(OnboardingUpload('trading_profile', 'a.pdf', pdfBytes));
      await pumpEventQueue();
      bloc.add(OnboardingSubmitTrader(draft, true));
      await pumpEventQueue();
      expect(bloc.state.error, 'submission_unconfirmed');
      expect(bloc.state.requiresRefresh, isTrue);
      bloc.add(OnboardingSubmitTrader(draft, true));
      await pumpEventQueue();
      expect(server.count('POST', '/manager-applications/'), 1);
      server.managerStatus = 'submitted';
      bloc.add(const OnboardingLoad());
      await pumpEventQueue();
      final tracking = RegistrationTracking.of(bloc.state.snapshot!.application('manager_registration'), null);
      expect(tracking.stage, RegistrationStage.pendingReview);
    });
    test('BLoC accepts the agreement and saves progress', () async {
      final store = MemoryProgressStore();
      final server = OnboardingServer();
      final bloc = OnboardingBloc(server.repository(progress: store), isCurrent: () => true);
      addTearDown(bloc.close);
      bloc.add(const OnboardingLoad());
      await pumpEventQueue();
      expect(bloc.state.snapshot!.agreementAccepted, isFalse);
      bloc.add(const OnboardingAcceptAgreement());
      await pumpEventQueue();
      expect(bloc.state.snapshot!.agreementAccepted, isTrue);
      bloc.add(OnboardingSaveProgress(RegistrationProgress(TraderType.individual, {'tradingName': 'T'}, countryId)));
      await pumpEventQueue();
      expect(bloc.state.progressSaved, isTrue);
      expect(store.saved[appId]?.fields['tradingName'], 'T');
    });
  });

  testWidgets('tracking panel shows returned reason and rejection finality', (tester) async {
    Future<void> pump(RegistrationTracking t) => tester.pumpWidget(MaterialApp(theme: shehnatTheme(),
        home: Scaffold(body: SingleChildScrollView(child: RegistrationTrackingPanel(tracking: t)))));
    await pump(RegistrationTracking.of(app('returned', reason: 'Add evidence', revision: 1), null));
    expect(find.text('Returned for correction. Update and resubmit.'), findsOneWidget);
    expect(find.text('Reason: Add evidence'), findsOneWidget);
    expect(find.text('Submitted revisions: 1'), findsOneWidget);
    await pump(RegistrationTracking.of(app('rejected', reason: 'Not eligible'), null));
    expect(find.text('Rejected. This decision is final unless the owner reopens it.'), findsOneWidget);
    await pump(RegistrationTracking.of(app('submitted'), null));
    expect(find.text('Submitted. Waiting for independent review.'), findsOneWidget);
  });
}
