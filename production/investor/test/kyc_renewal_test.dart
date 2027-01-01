import 'dart:convert';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/documents/pick_file.dart';
import 'package:shehnat_investor/features/kyc/domain/kyc_renewal.dart';
import 'package:shehnat_investor/features/kyc/presentation/kyc_renewal_section.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';

Map<String, dynamic> recorded({
  String? date = '2020-01-01',
  bool canSubmit = true,
  String? status,
  String? reason,
}) => {
  'idExpiryDate': date,
  'canSubmit': canSubmit,
  'status': status,
  'decisionReason': reason,
  'submittedAt': null,
};

void main() {
  const copy = InvestorStrings();

  Future<List<http.Request>> show(
    WidgetTester tester,
    Map<String, dynamic> Function() state, {
    http.Response Function()? submit,
  }) async {
    final sent = <http.Request>[];
    final client = MockClient((request) async {
      if (request.method == 'GET') {
        return http.Response(jsonEncode(state()), 200);
      }
      sent.add(request);
      if (request.url.path == '/api/v1/me/documents') {
        final type = (jsonDecode(request.body) as Map)['documentType'];
        return http.Response(
          jsonEncode({
            'documentId': 'd-$type',
            'documentVersionId': 'v-$type',
            'scanStatus': 'clean',
          }),
          201,
        );
      }
      return submit!();
    });
    final api = InvestorApi(ApiClient(baseUrl: 'https://test.invalid', token: 'fixture', httpClient: client));
    await tester.pumpWidget(
      RepositoryProvider<PickFile?>.value(
        value: ({acceptedTypeGroups = const []}) async => XFile.fromData(
          Uint8List.fromList([1, 2, 3]),
          name: 'id.pdf',
          path: 'id.pdf',
        ),
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: KycRenewalSection(api: api)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return sent;
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  test('an ID is valid through its expiry date and due 30 days before', () {
    final renewal = KycRenewal.fromJson(recorded(date: '2027-03-31'));
    expect(renewal.isExpired(DateTime(2027, 3, 31, 23)), isFalse);
    expect(renewal.isExpired(DateTime(2027, 4, 1)), isTrue);
    expect(renewal.isDue(DateTime(2027, 2, 28)), isFalse);
    expect(renewal.isDue(DateTime(2027, 3, 1)), isTrue);
    final unknown = KycRenewal.fromJson(recorded(date: null));
    expect(unknown.isExpired(DateTime(2027)), isFalse);
    expect(unknown.needsAction(DateTime(2027)), isFalse);
  });

  testWidgets('nothing is shown without a recorded date or renewal', (t) async {
    await show(t, () => recorded(date: null));
    expect(find.text(copy.renewalTitle), findsNothing);
  });

  testWidgets('a valid ID offers no renewal; a pending one offers no second', (
    t,
  ) async {
    await show(t, () => recorded(date: '2999-01-01'));
    expect(find.text(copy.renewalStart), findsNothing);
    await t.pumpWidget(const SizedBox());
    await show(t, () => recorded(status: 'submitted', canSubmit: false));
    expect(find.text(copy.renewalInReview), findsOneWidget);
    expect(find.text(copy.renewalStart), findsNothing);
  });

  testWidgets('an expired investor submits the new ID and sees it in review', (
    t,
  ) async {
    var state = recorded();
    final sent = await show(
      t,
      () => state,
      submit: () {
        state = recorded(status: 'submitted', canSubmit: false);
        return http.Response(
          jsonEncode({'status': 'submitted', 'approvalRequestId': 'r'}),
          200,
        );
      },
    );
    expect(find.text(copy.renewalExpired), findsOneWidget);
    await tap(t, copy.renewalStart);
    await tap(t, copy.renewalSubmit);
    expect(find.byKey(const Key('renewal-error')), findsOneWidget);
    expect(sent, isEmpty);

    await t.tap(find.byType(DropdownButtonFormField<String>));
    await t.pumpAndSettle();
    await t.tap(find.text(copy.idTypeLabel('passport')).last);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).at(0), ' N-1 ');
    await t.enterText(find.byType(TextField).at(1), '01-02-2999');
    await tap(t, copy.upload(copy.photoIdentification));
    await tap(t, copy.upload(copy.proofOfAddress));
    await tap(t, copy.renewalSubmit);

    expect(jsonDecode(sent.last.body), {
      'idType': 'passport',
      'idNumber': 'N-1',
      'idExpiryDate': '2999-02-01',
      'documentVersionIds': ['v-photo_id', 'v-proof_of_address'],
    });
    expect(find.text(copy.renewalInReview), findsOneWidget);
    expect(find.text(copy.renewalSubmit), findsNothing);
  });

  testWidgets('files staff prepared are offered and can be submitted', (t) async {
    final sent = await show(
      t,
      () => {
        ...recorded(),
        'preparedDocuments': [
          for (final type in ['photo_id', 'proof_of_address'])
            {
              'documentVersionId': 'staff-$type',
              'documentType': type,
              'filename': '$type.pdf',
            },
        ],
      },
      submit: () => http.Response(jsonEncode({'status': 'submitted'}), 200),
    );
    await tap(t, copy.renewalStart);
    expect(find.text(copy.renewalPrepared), findsOneWidget);
    await t.tap(find.byType(DropdownButtonFormField<String>));
    await t.pumpAndSettle();
    await t.tap(find.text(copy.idTypeLabel('passport')).last);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).at(0), 'N-1');
    await t.enterText(find.byType(TextField).at(1), '01-02-2999');
    await tap(t, copy.renewalSubmit);
    expect((jsonDecode(sent.single.body) as Map)['documentVersionIds'], [
      'staff-photo_id',
      'staff-proof_of_address',
    ]);
  });

  testWidgets('a rejected renewal shows the reason and can be sent again', (
    t,
  ) async {
    await show(t, () => recorded(status: 'rejected', reason: 'Unreadable'));
    expect(find.textContaining('Unreadable', findRichText: true), findsOneWidget);
    await tap(t, copy.renewalStart);
    expect(find.text(copy.renewalSubmit), findsOneWidget);
  });
}
