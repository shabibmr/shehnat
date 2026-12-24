import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show click, start;

/// Serves one recorded verification state to the real app.
InvestorFixture fixtureFor(
  String kycStatus, {
  String? application,
  String partyStatus = 'active',
}) => InvestorFixture(verified: kycStatus == 'approved')
  ..intercept = (request) async => switch (request.url.path) {
    '/api/v1/me/party' when request.method == 'GET' => http.Response(
      jsonEncode({
        'id': 'party-1',
        'display_name': 'Amina',
        'first_name': 'Amina',
        'status': partyStatus,
        'kyc_status': kycStatus,
        'version': 1,
        'equity_eligible': false,
      }),
      200,
    ),
    '/api/v1/me/applications' => http.Response(
      jsonEncode({
        'items': [
          if (application != null)
            {
              'id': 'app-1',
              'application_type': 'identity_kyc',
              'status': application,
              'current_revision': 1,
              'version': 2,
              'decision_reason':
                  application == 'returned' || application == 'rejected'
                  ? 'The address is unreadable'
                  : null,
            },
        ],
      }),
      200,
    ),
    _ => null,
  };

void main() {
  const copy = InvestorStrings();
  final actions = [
    copy.startIdentityVerification,
    copy.kycContinueApplication,
    copy.kycCorrectApplication,
  ];

  for (final (kyc, application, message, action) in [
    ('not_submitted', null, copy.verificationNotStarted, actions[0]),
    ('not_submitted', 'draft', copy.completeTheIdentityApplicationBefore, actions[1]),
    ('pending', 'submitted', copy.applicationReceived, null),
    ('pending', 'under_review', copy.applicationBeingReviewed, null),
    ('pending', null, copy.applicationBeingReviewed, null),
    ('pending', 'returned', copy.correctTheRequestedDetailsAnd, actions[2]),
    ('rejected', 'rejected', copy.resubmissionIsUnavailableContactSupport, null),
    ('approved', 'approved', copy.identityVerificationCompleted, null),
    ('expired', 'approved', copy.verificationExpiredContact, null),
    ('not_submitted', 'withdrawn', copy.applicationWithdrawnContact, null),
  ]) {
    testWidgets('$kyc with ${application ?? 'no'} application has its own message and next step', (
      tester,
    ) async {
      final router = await start(
        tester,
        fixtureFor(kyc, application: application),
      );
      router.go('/kyc/status');
      await tester.pumpAndSettle();
      expect(find.text(message), findsOneWidget);
      for (final label in actions) {
        expect(find.text(label), label == action ? findsOneWidget : findsNothing);
      }
      expect(
        find.text('The address is unreadable'),
        application == 'returned' || application == 'rejected'
            ? findsOneWidget
            : findsNothing,
      );
      expect(find.text(copy.accountRestricted), findsNothing);
      if (action != null) {
        await click(tester, action);
        expect(find.byKey(const Key('screen-REG-04')), findsOneWidget);
      }
    });
  }

  testWidgets('a restricted account is explained and offers no application action', (
    tester,
  ) async {
    final router = await start(
      tester,
      fixtureFor('pending', application: 'returned', partyStatus: 'suspended'),
    );
    router.go('/kyc/status');
    await tester.pumpAndSettle();
    expect(find.textContaining(copy.accountRestrictedBody, findRichText: true), findsOneWidget);
    for (final label in actions) {
      expect(find.text(label), findsNothing);
    }
  });

  testWidgets('a returned investor sent back from a money link can correct the application', (
    tester,
  ) async {
    final router = await start(
      tester,
      fixtureFor('pending', application: 'returned'),
    );
    router.go('/wallet/add');
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/kyc/status');
    expect(find.text(copy.kycCorrectApplication), findsOneWidget);
  });

  testWidgets('the status page fits 320 px with 200% text', (tester) async {
    final router = await start(
      tester,
      fixtureFor('pending', application: 'returned'),
    );
    tester.view.physicalSize = const Size(320, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    router.go('/kyc/status');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await click(tester, copy.kycCorrectApplication);
    expect(tester.takeException(), isNull);
  });
}
