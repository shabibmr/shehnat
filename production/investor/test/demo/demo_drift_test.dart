import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/api/endpoints.dart';

import 'demo_support.dart';

const _id = '00000000-0000-7000-8000-0000000000aa';

void main() {
  test('every InvestorApi call is a listed endpoint the demo knows', () async {
    final sent = <http.Request>[];
    final api = InvestorApi(
      ApiClient(
        baseUrl: 'https://demo.invalid',
        httpClient: MockClient((request) async {
          sent.add(request);
          return http.Response(
            '{}',
            200,
            headers: {'x-statement-sha256': '0' * 64},
          );
        }),
      ),
    );
    final calls = <String, Future<Object?> Function()>{
      'listingDetail': () => api.listingDetail(_id),
      'registerPushDevice': () => api.registerPushDevice('t' * 20, 'android'),
      'removePushDevice': () => api.removePushDevice('t' * 20),
      'notificationPreferences': () => api.notificationPreferences(),
      'setNotificationPreferences': () =>
          api.setNotificationPreferences({'money': true}),
      'portfolio': () => api.portfolio(),
      'holding': () => api.holding(_id),
      'progress': () => api.progress(_id),
      'quantities': () => api.quantities(_id),
      'quantitySummaries': () =>
          api.quantitySummaries([(listingId: _id, versionId: null)]),
      'postedReturns': () => api.postedReturns(),
      'postedReturnsSummary': () => api.postedReturnsSummary(),
      'countries': () => api.countries(),
      'categories': () => api.categories(),
      'listingOptions': () => api.listingOptions(),
      'register': () => api.register(firstName: 'a', displayName: 'a'),
      'me': () => api.me(),
      'party': () => api.party(),
      'updateDisplayName': () =>
          api.updateDisplayName(displayName: 'a', version: 1),
      'recoverKycEvidence': () => api.recoverKycEvidence(),
      'kycProfile': () => api.kycProfile(),
      'legalDocuments': () => api.legalDocuments(),
      'legalConsentHistory': () => api.legalConsentHistory(),
      'applicationComments': () => api.applicationComments(_id),
      'applications': () => api.applications(),
      'createApplication': () => api.createApplication('identity_kyc'),
      'submitKyc': () => api.submitKyc(_id, {}),
      'kycRenewal': () => api.kycRenewal(),
      'submitKycRenewal': () => api.submitKycRenewal({}),
      'documents': () => api.documents(),
      'uploadDocument': () => api.uploadDocument({}),
      'listings': () => api.listings(),
      'funding': () => api.funding(_id),
      'contribute': () => api.contribute(_id, '1', idempotencyKey: 'k'),
      'wallet': () => api.wallet(),
      'withdrawalOptions': () => api.withdrawalOptions(),
      'bankAccounts': () => api.bankAccounts(),
      'bankHistory': () => api.bankHistory(),
      'addBankAccount': () => api.addBankAccount({}),
      'setDefaultBankAccount': () => api.setDefaultBankAccount(_id, 1),
      'removeBankAccount': () => api.removeBankAccount(_id, 1),
      'withdrawals': () => api.withdrawals(),
      'requestWithdrawal': () => api.requestWithdrawal(
        bankId: _id,
        bankVersion: 1,
        amountCents: '1',
        idempotencyKey: 'k',
      ),
      'withdrawalOutcome': () => api.withdrawalOutcome(
        bankId: _id,
        bankVersion: 1,
        amountCents: '1',
        idempotencyKey: 'k',
      ),
      'equity': () => api.equity(),
      'equityStatement': () => api.equityStatement(),
      'equityCapital': () => api.equityCapital(),
      'accountActivity': () => api.accountActivity(),
      'topUpHistory': () => api.topUpHistory(),
      'createFundingRequest': () =>
          api.createFundingRequest(amountCents: '1', idempotencyKey: 'k'),
      'uploadFundingProof': () => api.uploadFundingProof(
        id: _id,
        filename: 'a',
        mimeType: 'application/pdf',
        bytes: [1],
      ),
      'notifications': () => api.notifications(),
      'markNotificationRead': () => api.markNotificationRead(_id),
      'walletTransactions': () => api.walletTransactions(),
      'walletStatement': () => api.walletStatement(
        from: '2027-01-01',
        through: '2027-01-02',
        format: 'csv',
      ),
    };

    // Dart tests cannot list a class's methods, so read them from the source.
    final source = File('lib/api/api_client.dart').readAsStringSync();
    final declared = RegExp(r'^  (?:Future<[^=;(]*>) (\w+)\(', multiLine: true)
        .allMatches(source.substring(source.indexOf('class InvestorApi')))
        .map((m) => m[1]!)
        .toSet();
    expect(
      calls.keys.toSet(),
      declared,
      reason: 'add new methods to this test',
    );

    final demo = DemoHarness();
    for (final MapEntry(key: name, value: call) in calls.entries) {
      sent.clear();
      await call();
      final request = sent.single;
      final listed = investorEndpoints.any(
        (e) =>
            e.method == request.method &&
            RegExp('^${e.path.replaceAll(RegExp(r':\w+|\{\w+\}'), '[^/]+')}\$')
                .hasMatch(request.url.path),
      );
      expect(listed, isTrue, reason: '$name is missing from investorEndpoints');

      // An unknown id is fine; an unknown route is not.
      final answer = await demo.backend.send(
        http.Request(request.method, request.url)
          ..headers.addAll(request.headers)
          ..body = request.body,
      );
      final body = await answer.stream.bytesToString();
      if (answer.statusCode == 404) {
        expect(
          request.url.path,
          matches(RegExp('$_id|outcome')),
          reason: '$name: $body',
        );
      }
    }
  });
}
