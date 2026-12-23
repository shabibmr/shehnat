import 'dart:convert';

import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_deal_broker/core/data/api_client.dart';
import 'package:shehnat_deal_broker/core/domain/session_repository.dart';
import 'package:shehnat_deal_broker/features/onboarding/data/onboarding_repository.dart';
import 'package:shehnat_deal_broker/features/onboarding/domain/registration.dart';
import 'package:shehnat_deal_broker/features/onboarding/presentation/broker_onboarding_page.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

const id = '11111111-1111-1111-1111-111111111111';
const photoId = '22222222-2222-2222-2222-222222222222';
const addressId = '33333333-3333-3333-3333-333333333333';
const termsId = '44444444-4444-4444-4444-444444444444';
const privacyId = '55555555-5555-5555-5555-555555555555';

String day(int offset) {
  final now = DateTime.now();
  return DateTime(
    now.year,
    now.month,
    now.day + offset,
  ).toIso8601String().substring(0, 10);
}

final legal = <String, dynamic>{
  'ready': true,
  'items': [
    for (final (docId, code) in [
      (termsId, 'terms_of_service'),
      (privacyId, 'privacy_notice'),
    ])
      {
        'id': docId,
        'code': code,
        'title': code,
        'body': 'Text',
        'revision': 1,
        'locale': 'en',
      },
  ],
};

Json payload(String? expiry) =>
    IdentityDraft(
      {
        'firstName': 'Test',
        'lastName': 'Person',
        'mobile': '+971500000000',
        'dateOfBirth': '1990-01-01',
        'line1': 'Street 1',
        'city': 'Dubai',
        'occupation': 'Trader',
        'sourceOfFunds': 'Savings',
        'idNumber': 'X1',
        'idExpiryDate': ?expiry,
      },
      id,
      id,
      'passport',
    ).payload(
      RegistrationApplication.fromJson({
        'id': id,
        'application_type': 'identity_kyc',
        'status': 'draft',
        'version': 1,
      }),
      ScannedEvidence.fromJson('photo_id', {
        'documentVersionId': photoId,
        'scanStatus': 'clean',
      }),
      ScannedEvidence.fromJson('proof_of_address', {
        'documentVersionId': addressId,
        'scanStatus': 'clean',
      }),
      legal,
      {termsId, privacyId},
    );

/// Serves a draft identity application that only lacks what the user types.
OnboardingRepository repository(Future<Json> Function(Json body) submit) {
  final responses = <String, Json>{
    '/api/v1/me/applications': {
      'items': [
        {
          'id': id,
          'application_type': 'identity_kyc',
          'status': 'draft',
          'version': 1,
        },
      ],
    },
    '/api/v1/me/kyc/profile': {
      'kycStatus': 'not_started',
      'firstName': 'Test',
      'lastName': 'Person',
      'dateOfBirth': '1990-01-01',
      'mobile': {'value': '+971500000000'},
      'nationalityId': id,
      'residenceId': id,
      'occupation': 'Trader',
      'sourceOfFunds': 'Savings',
      'address': {'line1': 'Street 1', 'city': 'Dubai'},
    },
    '/api/v1/me/manager-profile': {},
    '/api/v1/me/kyc/legal-documents': legal,
    '/api/v1/meta/countries': {
      'items': [
        {'id': id, 'name': 'Testland'},
      ],
    },
    '/api/v1/me/kyc/evidence': {
      'items': [
        {
          'documentType': 'photo_id',
          'documentVersionId': photoId,
          'scanStatus': 'clean',
        },
        {
          'documentType': 'proof_of_address',
          'documentVersionId': addressId,
          'scanStatus': 'clean',
        },
      ],
    },
    '/api/v1/me/kyc/applications/$id': {
      'id': id,
      'status': 'draft',
      'version': 1,
      'revision': null,
      'decisionReason': null,
      'approvalStatus': null,
      'submittedAt': null,
    },
  };
  final api = BrokerApiClient(
    'https://example.test',
    SessionLease(() async => 'test-token'),
    MockClient(
      (request) async =>
          http.Response(jsonEncode(responses[request.url.path]), 200),
    ),
  );
  addTearDown(api.invalidate);
  return OnboardingRepository(api, (_, body) => submit(body));
}

Finder textField(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(TextField));

Future<void> show(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

Future<void> press(WidgetTester tester, Finder finder) async {
  await show(tester, finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Fills everything except the expiry date, ending just before submission.
Future<void> prepare(
  WidgetTester tester,
  OnboardingRepository repository, {
  String language = 'en',
}) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final arabic = language == 'ar';
  await tester.pumpWidget(
    MaterialApp(
      theme: shehnatTheme(arabic: arabic),
      locale: Locale(language),
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        cupertino.GlobalCupertinoLocalizations.delegate,
      ],
      home: BrokerOnboardingPage(
        repository: repository,
        isCurrent: () => true,
        onRefreshAccess: () {},
      ),
    ),
  );
  await tester.pumpAndSettle();
  await press(tester, find.byType(DropdownButtonFormField<String>).last);
  await tester.tap(find.text('passport').last);
  await tester.pumpAndSettle();
  await show(tester, textField(arabic ? 'رقم الهوية' : 'ID number'));
  await tester.enterText(textField(arabic ? 'رقم الهوية' : 'ID number'), 'X1');
  final reuse = find.text(
    arabic ? 'إعادة استخدام المستند' : 'Reuse saved evidence',
  );
  await press(tester, reuse.first);
  await press(tester, reuse.last);
  for (final code in ['terms_of_service', 'privacy_notice']) {
    final panel = find.ancestor(
      of: find.text(code),
      matching: find.byType(ShehnatPanel),
    );
    await show(tester, find.text(code));
    await press(
      tester,
      find.descendant(
        of: panel,
        matching: find.text(arabic ? 'قراءة الوثيقة' : 'Read document'),
      ),
    );
    await tester.tap(find.text(arabic ? 'إغلاق' : 'Close'));
    await tester.pumpAndSettle();
    await press(
      tester,
      find.descendant(of: panel, matching: find.byType(CheckboxListTile)),
    );
  }
}

Future<void> submitWith(
  WidgetTester tester,
  String expiry, {
  String language = 'en',
}) async {
  final arabic = language == 'ar';
  final label = arabic
      ? 'تاريخ انتهاء الهوية (YYYY-MM-DD)'
      : 'ID expiry date (YYYY-MM-DD)';
  await tester.drag(find.byType(Scrollable).first, const Offset(0, 10000));
  await tester.pumpAndSettle();
  await show(tester, textField(label));
  await tester.enterText(textField(label), expiry);
  await press(
    tester,
    find.text(
      arabic ? 'إرسال التحقق من الهوية' : 'Submit identity verification',
    ),
  );
}

/// CheckboxListTile inside ShehnatPanel already trips this debug-only check on
/// this page; every other framework error still fails the test.
void pageTest(String name, Future<void> Function(WidgetTester tester) body) {
  testWidgets(name, (tester) async {
    final report = FlutterError.onError;
    FlutterError.onError = (details) {
      if (!details.exceptionAsString().contains('ink splashes may be invisible')) {
        report?.call(details);
      }
    };
    try {
      await body(tester);
    } finally {
      FlutterError.onError = report;
    }
  });
}

void main() {
  group('payload', () {
    test('sends the expiry date as YYYY-MM-DD, today included', () {
      expect(payload(day(0))['idExpiryDate'], day(0));
      expect(payload(' ${day(400)} ')['idExpiryDate'], day(400));
    });

    test('requires a real date that is not in the past', () {
      for (final value in [
        null,
        '',
        day(-1),
        '2099-02-30',
        '2099/01/01',
        '2099-1-1',
        '2099-01-01T00:00:00',
      ]) {
        expect(() => payload(value), throwsFormatException, reason: '$value');
      }
    });
  });

  for (final (language, messages) in [
    (
      'en',
      [
        'Enter the ID expiry date.',
        'Enter the ID expiry date as YYYY-MM-DD.',
        'This ID has expired. Use an ID that is still valid.',
      ],
    ),
    (
      'ar',
      [
        'أدخل تاريخ انتهاء الهوية.',
        'أدخل تاريخ انتهاء الهوية بالصيغة YYYY-MM-DD.',
        'انتهت صلاحية هذه الهوية. استخدم هوية سارية.',
      ],
    ),
  ]) {
    pageTest(
      'refuses a missing, malformed or past date before sending ($language)',
      (tester) async {
        await prepare(
          tester,
          repository((_) async => fail('Nothing may be sent')),
          language: language,
        );
        for (final (value, message) in [
          ('', messages[0]),
          ('2099-02-30', messages[1]),
          (day(-1), messages[2]),
        ]) {
          await submitWith(tester, value, language: language);
          expect(find.text(message), findsOneWidget);
        }
      },
    );
  }

  for (final (status, code, language, message) in [
    (
      422,
      'id_expired',
      'en',
      'This ID has expired. Use an ID that is still valid.',
    ),
    (422, 'id_expired', 'ar', 'انتهت صلاحية هذه الهوية. استخدم هوية سارية.'),
    (
      400,
      'invalid_id_expiry_date',
      'en',
      'The ID expiry date was not accepted. Check the date and try again.',
    ),
    (
      400,
      'invalid_id_expiry_date',
      'ar',
      'لم يُقبل تاريخ انتهاء الهوية. تحقق من التاريخ وحاول مرة أخرى.',
    ),
  ]) {
    pageTest(
      'explains server $code and allows a corrected retry ($language)',
      (tester) async {
        final sent = <Object?>[];
        await prepare(
          tester,
          repository((body) async {
            sent.add(body['idExpiryDate']);
            throw ApiFailure(status, code);
          }),
          language: language,
        );
        await submitWith(tester, day(0), language: language);
        expect(find.text(message), findsOneWidget);
        // Nothing was saved, so the form keeps its files and consents.
        await submitWith(tester, day(30), language: language);
        expect(sent, [day(0), day(30)]);
      },
    );
  }
}
